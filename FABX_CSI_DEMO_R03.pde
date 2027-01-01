import processing.serial.*;
import java.io.*;
import java.util.*;

// FABX CSI DEMO R03 — leitura direta validada no diagnostico.
// Receptor ESP32 em /dev/ttyACM0, firmware CSI existente, sem alteracoes.
final String PORTA = "/dev/ttyACM0";
final int BAUD = 921600;
final int TEMPO_SEM_SINAL_MS = 3000;
// Detector por variacao temporal das amplitudes individuais.
// Parametros iniciais mantidos na classe FABXMotionDetector.
final float SUAVIZACAO = 0.16;
final int JANELA_MEDIA_MS = 300; // Apenas indicador auxiliar, nao controla a esfera.
final int FPS_VIDEO = 30;
final int MAX_LINHA = 8192;
final int MAX_BYTES_POR_FRAME = 262144;

// Historico exclusivamente visual: nao realimenta o detector.
final int HIST_MAX = 600;
float[] historicoAtividade = new float[HIST_MAX];
float[] historicoLimiar = new float[HIST_MAX];
int historicoPos = 0;
int historicoN = 0;
long ultimoHistoricoMs = -1;

processing.serial.Serial receptor;
StringBuilder linhaAtual = new StringBuilder();
ArrayDeque<Amostra> janela = new ArrayDeque<Amostra>();
float somaAmplitude = 0;
float mediaCSI = 0;
FABXMotionDetector detector = new FABXMotionDetector();
FABXMotionDetector.DetectorState estadoDetector;
// Camada experimental de estabilizacao: nao modifica o detector CSI original.
FABXTemporalRepouso repousoTemporal = new FABXTemporalRepouso();
boolean movimentoVisual = false;


float rssi = -100;
float intensidadeSuave = 0;
long inicioMs;
long ultimoPacoteMs = -1;
long totalCSI = 0;
long invalidos = 0;
long bytesRecebidos = 0;
long linhasRecebidas = 0;
long linhasIgnoradas = 0;
long linhasExcedidas = 0;
String estadoSerial = "AGUARDANDO";
String ultimaMensagem = "";
String pastaDesktop = System.getProperty("user.home") + "/Desktop";
PrintWriter dadosLog;
PrintWriter diagnostico;
String idSessao;
boolean encerrado = false;

class Amostra {
  long ms;
  float amplitude;
  float rssi;
  float[] amplitudes;
  Amostra(long t, float a, float r, float[] amps) { ms=t; amplitude=a; rssi=r; amplitudes=amps; }
}

Process gravador;
String estadoGravacao = "AGUARDANDO";
String destinoVideo = "";

void settings() { size(1280, 720, P2D); }

void setup() {
  frameRate(60);
  surface.setTitle("FABX CSI DEMO R03 - ao vivo");
  inicioMs = millis();
  idSessao = new java.text.SimpleDateFormat("yyyyMMdd_HHmmss").format(new Date());
  diagnostico = createWriter(pastaDesktop + "/FABX_CSI_DIAGNOSTICO_DEMO_R03_" + idSessao + ".txt");
  registrar("FABX CSI DEMO R03 | porta=" + PORTA + " | baud=" + BAUD);
  registrar("Detector CSI: warmup=" + detector.warmupMeasureSec + "s; janela=" + detector.windowSec +
    "s; calibracao=" + detector.calibSec + "s; MAD x " + detector.thresholdMultiplier +
    "; histerese=" + detector.hysteresisLow);
  registrar("Camada temporal R03: ativacao 0.05s; repouso 0.40s; persistencia continua.");
  registrar("Mascara fixa: 190 pares, indices 2 a 191; ordem Q,I.");
  try {
    receptor = new processing.serial.Serial(this, PORTA, BAUD);
    // Nao usar clear(), bufferUntil() nem serialEvent().
    estadoSerial = "SERIAL CONECTADA - aguardando CSI";
    registrar("Porta serial aberta.");
    dadosLog = createWriter(pastaDesktop + "/FABX_CSI_AO_VIVO_DEMO_R03_" + idSessao + ".csv");
    dadosLog.println("tempo_ms,amplitude_csi,rssi_dbm,fase,atividade,limiar,movimento_original,movimento_visual,faixa_atividade,segundos_estaveis");
    dadosLog.flush();
    iniciarGravacao();
  } catch (Exception e) {
    estadoSerial = "FALHA SERIAL - verificar diagnostico";
    registrar("Falha ao abrir serial: " + e);
  }
}

void draw() {
  lerSerial();
  background(9, 13, 24);
  long agora = millis();
  while (!janela.isEmpty() && janela.peekFirst().ms < agora - JANELA_MEDIA_MS) {
    somaAmplitude -= janela.removeFirst().amplitude;
  }
  if (!janela.isEmpty()) mediaCSI = somaAmplitude / janela.size();
  boolean sinalAtivo = ultimoPacoteMs >= 0 && agora - ultimoPacoteMs < TEMPO_SEM_SINAL_MS;
  // LOGICA ORIGINAL DA ESFERA: mantida sem alteracoes.
  boolean detectando = estadoDetector != null && estadoDetector.phase.equals(FABXMotionDetector.DETECT);
  float alvo = (sinalAtivo && detectando && movimentoVisual) ? 1.0 : 0.0;
  intensidadeSuave = lerp(intensidadeSuave, alvo, SUAVIZACAO);
  float tempo = (agora-inicioMs)/1000.0;
  float raio = 34;
  float alcance = (width/2.0-raio-24)*intensidadeSuave;
  float x = width/2.0 + sin(TWO_PI*0.65*tempo)*alcance;
  float y = height/2.0;
  // A posicao fisica original da esfera (centro da janela) foi preservada.
  // Painel de dados usa areas superior e inferior, sem sobrepor a trajetoria.
  stroke(40, 55, 75);
  strokeWeight(1);
  line(30, y, width-30, y);
  noStroke();
  if (sinalAtivo && intensidadeSuave > 0.65) fill(255, 105, 95);
  else fill(75, 210, 230);
  ellipse(x, y, raio*2, raio*2);

  fill(230); textSize(22);
  text("FABX AI LAB  /  Wi-Fi CSI  /  LIVE MONITOR", 28, 38);
  fill(145, 175, 197); textSize(13);
  text("2 x ESP32  |  ESP-NOW / CH 11  |  Processing  |  experimental CSI activity", 28, 60);

  // Dados na faixa superior: nenhuma interferencia na logica da esfera.
  fill(235); textSize(15);
  text("CSI: " + totalCSI + "  |  Invalidos: " + invalidos + "  |  RSSI: " +
    (sinalAtivo ? nf(rssi, 0, 0) + " dBm" : "--") +
    "  |  CSI medio: " + (sinalAtivo ? nf(mediaCSI, 0, 2) : "--"), 28, 89);
  String fase = estadoDetector == null ? "AGUARDANDO" : estadoDetector.phase.toUpperCase();
  String atividade = estadoDetector != null && Double.isFinite(estadoDetector.motionLevel) ?
    nf((float)estadoDetector.motionLevel, 0, 4) : "--";
  String limiar = estadoDetector != null && Double.isFinite(estadoDetector.threshold) ?
    nf((float)estadoDetector.threshold, 0, 4) : "--";
  text("Fase: " + fase + "  |  Atividade: " + atividade + "  |  Limiar: " + limiar +
    "  |  Tempo: " + nf(tempo, 0, 1) + " s", 28, 113);
  text("Detector: " + (estadoDetector != null && estadoDetector.inMotion ? "MOVIMENTO" : "REPOUSO") +
    "  |  Visual: " + (movimentoVisual ? "MOVIMENTO" : "REPOUSO") +
    "  |  Esfera: " + nf(intensidadeSuave*100, 0, 1) + "%", 28, 137);
  fill(sinalAtivo ? color(130, 210, 160) : color(245, 160, 105));
  text(sinalAtivo ? "CSI RECEBIDO" : estadoSerial, 28, 161);

  // Grafico posicionado abaixo da esfera, com series independentes.
  desenharMonitorCSI(28, 478, width-56, 152);
  fill(150, 172, 190); textSize(12);
  text("Janela CSI: 0.25s  |  Calibracao: 8s  |  MAD x 1.5  |  Histerese: 0.99" +
    "  |  Filtro visual: 0.05s / 0.40s", 28, 654);
  text("Atividade = diferenca temporal das amplitudes CSI logaritmicas; nao mede distancia ou localizacao.", 28, 675);
  fill(175); textSize(12);
  text("REC: " + estadoGravacao + "  |  Q ou ESC: finalizar MP4 + CSV + TXT", 28, 700);
  if (frameCount % 60 == 0) {
    if (estadoDetector != null && sinalAtivo) registrar("DETECTOR: t=" + agora + " fase=" + estadoDetector.phase + " atividade=" + estadoDetector.motionLevel + " limiar=" + estadoDetector.threshold + " movimento_original=" + estadoDetector.inMotion + " movimento_visual=" + movimentoVisual + " faixa=" + repousoTemporal.faixa + " estavel_s=" + repousoTemporal.segundosEstaveis);
    if (dadosLog != null) dadosLog.flush();
    if (diagnostico != null) diagnostico.flush();
  }
}

// Grafico passivo: recebe apenas copias das leituras ja calculadas.
void desenharMonitorCSI(float x, float y, float w, float h) {
  noFill(); stroke(55, 73, 94); strokeWeight(1); rect(x, y, w, h);
  for (int i=1; i<4; i++) line(x, y+h*i/4.0, x+w, y+h*i/4.0);
  fill(185); textSize(12); text("ATIVIDADE CSI (ciano)  /  LIMIAR (laranja)", x+8, y-10);
  if (historicoN < 2) return;
  float maxV = 0.01;
  for (int i=0; i<historicoN; i++) {
    int idx = (historicoPos-historicoN+i+HIST_MAX)%HIST_MAX;
    if (Float.isFinite(historicoAtividade[idx])) maxV = max(maxV, historicoAtividade[idx]);
    if (Float.isFinite(historicoLimiar[idx])) maxV = max(maxV, historicoLimiar[idx]);
  }
  maxV *= 1.15;
  for (int serie=0; serie<2; serie++) {
    stroke(serie==0 ? color(75,210,230) : color(255,168,92));
    strokeWeight(2);
    boolean anterior=false;
    float ax=0, ay=0;
    for (int i=0; i<historicoN; i++) {
      int idx = (historicoPos-historicoN+i+HIST_MAX)%HIST_MAX;
      float valor = serie==0 ? historicoAtividade[idx] : historicoLimiar[idx];
      if (!Float.isFinite(valor)) { anterior=false; continue; }
      float gx=x+w*i/(float)(HIST_MAX-1);
      float gy=y+h-constrain(valor/maxV,0,1)*h;
      if (anterior) line(ax,ay,gx,gy);
      ax=gx; ay=gy; anterior=true;
    }
  }
  strokeWeight(1);
}

void lerSerial() {
  if (receptor == null) return;
  try {
    int processados = 0;
    while (receptor.available() > 0 && processados < MAX_BYTES_POR_FRAME) {
      byte[] dados = receptor.readBytes();
      if (dados == null || dados.length == 0) break;
      processados += dados.length;
      for (int j = 0; j < dados.length; j++) {
        int valor = dados[j] & 0xFF;
        bytesRecebidos++;
        if (valor == 10) {
          processarLinha(linhaAtual.toString(), millis());
          linhaAtual.setLength(0);
        } else if (valor != 13) {
          if (linhaAtual.length() < MAX_LINHA) linhaAtual.append((char)valor);
          else {
            linhasExcedidas++;
            if (linhasExcedidas <= 3) registrar("AVISO: linha excedeu " + MAX_LINHA + " caracteres");
            linhaAtual.setLength(0);
          }
        }
      }
    }
  } catch (Exception e) {
    estadoSerial = "ERRO DURANTE LEITURA SERIAL";
    registrar("ERRO LEITURA: " + e);
    receptor.stop();
    receptor = null;
  }
}

void processarLinha(String linha, long agoraMs) {
  linhasRecebidas++;
  if (linha.length() > 0) {
    ultimaMensagem = linha.substring(0, min(100, linha.length()));
  }
  if (linha.indexOf("CSI_DATA,") < 0) {
    linhasIgnoradas++;
    if (linhasIgnoradas <= 20) registrar("OUTRA LINHA: " + ultimaMensagem);
    return;
  }
  Amostra a = interpretarCSI(linha, agoraMs);
  if (a == null) {
    invalidos++;
    if (invalidos <= 5) registrar("CSI INVALIDO: " + ultimaMensagem);
    return;
  }
  // Alimentar o detector UMA vez por quadro CSI valido, nunca uma vez por draw().
  estadoDetector = detector.update(a.amplitudes, a.ms / 1000.0);
  movimentoVisual = repousoTemporal.update(estadoDetector, a.ms / 1000.0);
  janela.addLast(a);
  somaAmplitude += a.amplitude;
  rssi = a.rssi;
  ultimoPacoteMs = a.ms;
  totalCSI++;
  // Amostragem passiva do grafico (~5 Hz), sem alterar detector, filtro ou logs.
  if (ultimoHistoricoMs < 0 || a.ms - ultimoHistoricoMs >= 200) {
    historicoAtividade[historicoPos] = (float)estadoDetector.motionLevel;
    historicoLimiar[historicoPos] = (float)estadoDetector.threshold;
    historicoPos = (historicoPos+1)%HIST_MAX;
    if (historicoN < HIST_MAX) historicoN++;
    ultimoHistoricoMs = a.ms;
  }
  if (totalCSI == 1) registrar("PRIMEIRO CSI VALIDO em " + a.ms + " ms");
  if (dadosLog != null) dadosLog.println(a.ms + "," + a.amplitude + "," + a.rssi + "," + estadoDetector.phase + "," + estadoDetector.motionLevel + "," + estadoDetector.threshold + "," + estadoDetector.inMotion + "," + movimentoVisual + "," + repousoTemporal.faixa + "," + repousoTemporal.segundosEstaveis);
  if (totalCSI % 100 == 0) registrar("CSI=" + totalCSI + " bytes=" + bytesRecebidos + " media=" + mediaCSI + " rssi=" + rssi);
}

Amostra interpretarCSI(String linha, long agoraMs) {
  int pos = linha.indexOf("CSI_DATA,");
  if (pos < 0) return null;
  String csv = linha.substring(pos);
  int inicioVetor = csv.indexOf('[');
  int fimVetor = csv.indexOf(']', inicioVetor);
  if (inicioVetor < 0 || fimVetor < 0) return null;
  String[] campos = split(csv.substring(0, inicioVetor), ',');
  if (campos.length < 24) return null;
  try {
    float r = Float.parseFloat(trim(campos[3]));
    int comprimento = Integer.parseInt(trim(campos[22]));
    int flag = Integer.parseInt(trim(campos[23]));
    String[] valores = split(csv.substring(inicioVetor+1, fimVetor), ',');
    if (!Float.isFinite(r) || comprimento != 384 || valores.length != 384 || (flag != 0 && flag != 1)) return null;
    int[] bruto = new int[384];
    for (int j=0; j<384; j++) bruto[j] = Integer.parseInt(trim(valores[j]));
    // Mascara fixa conservadora: preserva os mesmos indices em todas as janelas,
    // mesmo se first_word_invalid alternar. Descarta dois pares inclusive quando flag=0.
    float soma = 0;
    float[] amps = new float[190];
    for (int j=4; j<384; j+=2) {
      float q = bruto[j];
      float i = bruto[j+1];
      amps[(j-4)/2] = sqrt(i*i + q*q);
      soma += amps[(j-4)/2];
    }
    return new Amostra(agoraMs, soma/190.0f, r, amps);
  } catch (NumberFormatException e) {
    return null;
  }
}

void registrar(String mensagem) {
  println(mensagem);
  if (diagnostico != null) {
    diagnostico.println(mensagem);
    diagnostico.flush();
  }
}

String localizarJanelaX11(String titulo) {
  try {
    ProcessBuilder pb = new ProcessBuilder("xwininfo", "-name", titulo);
    pb.redirectErrorStream(true);
    Process p = pb.start();
    BufferedReader reader = new BufferedReader(new InputStreamReader(p.getInputStream()));
    String linha;
    String id = null;
    while ((linha = reader.readLine()) != null) {
      if (linha.contains("Window id:")) {
        java.util.regex.Matcher m = java.util.regex.Pattern.compile("0x[0-9a-fA-F]+").matcher(linha);
        if (m.find()) id = m.group();
      }
    }
    if (p.waitFor() == 0) return id;
  } catch (Exception e) { registrar("Consulta xwininfo: " + e); }
  return null;
}

void iniciarGravacao() {
  String display = System.getenv("DISPLAY");
  String sessao = System.getenv("XDG_SESSION_TYPE");
  if (display == null || (sessao != null && !sessao.equalsIgnoreCase("x11"))) {
    estadoGravacao = "SEM GRAVACAO: requer X11/DISPLAY";
    registrar(estadoGravacao);
    return;
  }
  try {
    String janelaId = null;
    for (int tentativa=0; tentativa<12 && janelaId==null; tentativa++) {
      janelaId = localizarJanelaX11("FABX CSI DEMO R03 - ao vivo");
      if (janelaId==null) delay(150);
    }
    if (janelaId == null) {
      estadoGravacao = "SEM GRAVACAO: janela X11 nao encontrada";
      registrar(estadoGravacao);
      return;
    }
    destinoVideo = pastaDesktop + "/FABX_CSI_LIVE_JANELA_DEMO_R03_" + idSessao + ".mp4";
    String log = pastaDesktop + "/FABX_CSI_FFMPEG_DEMO_R03_" + idSessao + ".txt";
    ArrayList<String> cmd = new ArrayList<String>();
    Collections.addAll(cmd, "ffmpeg", "-hide_banner", "-y", "-f", "x11grab", "-framerate", str(FPS_VIDEO),
      "-window_id", janelaId, "-draw_mouse", "0", "-i", display, "-an", "-c:v", "libx264",
      "-preset", "ultrafast", "-crf", "24", "-pix_fmt", "yuv420p", "-movflags", "+faststart", destinoVideo);
    ProcessBuilder pb = new ProcessBuilder(cmd);
    pb.redirectErrorStream(true);
    pb.redirectOutput(new File(log));
    gravador = pb.start();
    estadoGravacao = "REC - FFmpeg iniciado (verificar arquivo/log)";
    registrar("Video: " + destinoVideo);
    registrar("Log FFmpeg: " + log);
  } catch (Exception e) {
    estadoGravacao = "FALHA FFmpeg: veja diagnostico";
    registrar("ERRO FFMPEG: " + e);
  }
}

void pararGravacao() {
  if (gravador == null) return;
  try {
    OutputStream stdin = gravador.getOutputStream();
    stdin.write('q'); stdin.write('\n'); stdin.flush();
    boolean ok = gravador.waitFor(8, java.util.concurrent.TimeUnit.SECONDS);
    if (!ok) {
      registrar("FFmpeg ainda finalizando: " + destinoVideo);
      gravador.destroy();
    } else {
      registrar("FFmpeg finalizado com codigo: " + gravador.exitValue());
    }
  } catch (Exception e) { registrar("ERRO PARAR FFMPEG: " + e); }
  gravador = null;
  estadoGravacao = "GRAVACAO ENCERRADA";
}

void fecharRecursos() {
  if (encerrado) return;
  encerrado = true;
  registrar("FINAL: bytes=" + bytesRecebidos + " linhas=" + linhasRecebidas +
    " CSI=" + totalCSI + " invalidos=" + invalidos + " outras=" + linhasIgnoradas);
  pararGravacao();
  if (dadosLog != null) { dadosLog.flush(); dadosLog.close(); dadosLog = null; }
  if (receptor != null) { receptor.stop(); receptor = null; }
  if (diagnostico != null) { diagnostico.flush(); diagnostico.close(); diagnostico = null; }
}

void keyPressed() {
  if (key == 'q' || key == 'Q' || key == ESC) {
    key = 0;
    fecharRecursos();
    exit();
  }
}

void dispose() {
  fecharRecursos();
  super.dispose();
}

// EXPERIMENTO 07: filtro temporal na atividade agregada, sem alterar CSI.
// Regra: somente quando a atividade permanece em faixa estreita por 6s
// e o detector original ainda marca movimento, autorizar repouso visual.
// O criterio e uma HIPOTESE; pode gerar falsos repousos em movimentos continuos.
// FABX CSI Visual 08
// Histerese temporal por persistencia.
// Nao altera o detector CSI original.

class FABXTemporalRepouso {

  final double ATIVAR_SEG = 0.05;
final double PARAR_SEG = 0.40;

  double inicioMovimento = Double.NaN;
  double inicioRepouso = Double.NaN;

  double faixa = Double.NaN;
  double segundosEstaveis = 0;

  boolean visual = false;

  boolean update(FABXMotionDetector.DetectorState st, double t) {

    if (st == null ||
        !st.phase.equals(FABXMotionDetector.DETECT) ||
        !Double.isFinite(st.motionLevel) ||
        !Double.isFinite(st.threshold)) {

      inicioMovimento = Double.NaN;
      inicioRepouso = Double.NaN;

      segundosEstaveis = 0;
      faixa = Double.NaN;
      visual = false;

      return false;
    }

    // Campo de compatibilidade com a interface existente.
    // Nao representa mais a faixa de uma janela de 4 segundos.
    faixa = Double.NaN;

    if (st.inMotion) {

      inicioRepouso = Double.NaN;
      segundosEstaveis = 0;

      if (Double.isNaN(inicioMovimento)) {
        inicioMovimento = t;
      }

      if (!visual && t - inicioMovimento >= ATIVAR_SEG) {
        visual = true;
      }

    } else {

      inicioMovimento = Double.NaN;

      if (Double.isNaN(inicioRepouso)) {
        inicioRepouso = t;
      }

      segundosEstaveis = t - inicioRepouso;

      if (visual && segundosEstaveis >= PARAR_SEG) {
        visual = false;
      }
    }

    return visual;
  }
}
