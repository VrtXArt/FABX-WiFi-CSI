# Funcionamento técnico — R03

TX ESP32 → ESP-NOW → RX ESP32/CSI → serial → Processing → detector → filtro temporal → esfera e gráfico.

Os fontes locais ESP-CSI indicam canal 11, HT40 e transmissão nominal de 100 pacotes/s. O receptor usa 921600 baud. A correspondência exata dos binários gravados com os fontes não foi verificada.

O parser aceita 384 valores inteiros Q,I e descarta os dois primeiros pares, mantendo 190 amplitudes A = sqrt(I²+Q²). A atividade bruta é a média das diferenças absolutas entre log(1+A) de pacotes consecutivos. A suavização exponencial usa alpha = 1-exp(-dt/0,25). Os tempos são de chegada ao computador, não timestamps de rádio.

Aquecimento de 3 s; calibração de 8 s com pelo menos 20 amostras; limiar = mediana + 1,5 × max(0,00001; 1,4826 × MAD). Histerese 0,99. Persistência visual: ativação 0,05 s, repouso 0,40 s. Esfera oscilatória de 0,65 Hz, suavização visual 0,16. A posição da esfera não indica posição física.

Teste de 01/01/2027: 2238 pacotes CSI aceitos, zero inválidos registrados; vídeo de 75,5 s. Não há anotação independente de movimentos físicos para calcular acurácia. A sensibilidade depende da geometria, reflexões e interferências. O CSV contém métricas agregadas, não os pares I/Q brutos. Os registros históricos usam a identificação R02, embora correspondam à sessão final R03.

ESP-CSI commit: `8633d67152db2808f141cc1595970aa9cf406045`
