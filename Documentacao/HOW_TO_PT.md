# Instalação e uso

Ambiente utilizado: Ubuntu 24.04, Processing 4.3.4, biblioteca Serial, dois ESP32 com firmwares ESP-CSI csi_send e csi_recv compatíveis. FFmpeg e xwininfo são necessários para gravação automática em X11.

Alimente o transmissor e conecte o receptor ao USB. Confira a porta serial (padrão /dev/ttyACM0) e as permissões de acesso. Abra FABX_CSI_DEMO_R03.pde no Processing e execute. Se necessário, reinicie o receptor pelo botão EN. Aguarde a chegada dos pacotes e permaneça imóvel durante aquecimento e calibração. Observe a resposta da esfera e do gráfico. Q ou ESC encerra e finaliza os registros no Desktop.

Para reproduzir os firmwares, consulte os exemplos csi_send e csi_recv do ESP-CSI da Espressif. Use canal 11, HT40 e configure a UART do receptor para 921600. A revisão exata do repositório e a configuração integral de compilação ainda precisam ser confirmadas antes de prometer reprodução idêntica. Não é necessário regravar os dispositivos já funcionais.

## Compilação dos firmwares incluídos

Instale e ative o ESP-IDF 5.5.0.
Os projetos estão em Firmware/csi_send e Firmware/csi_recv.

Entre separadamente em cada diretório e execute:

    idf.py build

As dependências são declaradas nos manifestos e dependencies.lock.

Para gravar uma placa, substitua PORTA pela porta serial correta:

    idf.py -p PORTA flash

Identifique corretamente transmissor e receptor antes da gravação.
Não regrave dispositivos que já estejam funcionando.

Os fontes e configurações foram preservados, mas a compilação
desta cópia de distribuição ainda não foi validada.
