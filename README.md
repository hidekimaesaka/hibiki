# Hibiki

Player de música local em C++20 e Qt Quick para computadores x86-64. O uso é offline. O Hibiki não baixa músicas, não exige conta e não envia o acervo a um servidor.

[Baixar a versão 0.2.1](https://github.com/hidekimaesaka/hibiki/releases/tag/v0.2.1) · [Todas as versões](https://github.com/hidekimaesaka/hibiki/releases) · [Reportar problema](https://github.com/hidekimaesaka/hibiki/issues)

## Sumário

- [Visão geral e recursos](#visão-geral-da-interface)
- [Stack tecnológica e arquitetura](#stack-tecnológica-e-decisões)
- [Guia de uso detalhado](#guia-de-uso-detalhado)
- [Áudio e caminho do sinal](#áudio-e-caminho-do-sinal)
- [Solução de problemas](#solução-de-problemas)
- [Abertura e primeiro uso](#abrir)
- [Desenvolvimento e compilação](#desenvolvimento)
- [Validação](#validação-e-estado-da-versão)
- [Dependências e distribuição](#dependências-e-distribuição)

## Visão geral da interface

O Hibiki é um reprodutor desktop para quem mantém uma coleção própria de arquivos de áudio. A interface organiza o acervo por álbum, artista, faixa, pasta, gênero e ano. A reprodução é independente da biblioteca: uma fila de faixas pode continuar tocando enquanto o usuário navega e edita playlists.

![Tela inicial do Hibiki](docs/images/hibiki-inicio.png)

![Tela de álbum durante reprodução com uma coleção de demonstração](docs/images/hibiki-album.png)

A visão de álbum apresenta a capa em grande formato, título, artista e faixas, com navegação superior e controles de reprodução na base.

### Recursos disponíveis

| Área | Recursos |
| --- | --- |
| Biblioteca | Importação de arquivos e pastas, monitoramento periódico, metadados, capas, pesquisa e filtros. |
| Organização | Álbuns, artistas, músicas, pastas, gêneros, anos, favoritas, histórico, possíveis duplicatas e arquivos ausentes. |
| Playlists | Criação, edição, duplicação, ordenação manual, coleções virtuais e importação/exportação M3U8. |
| Reprodução | Fila editável, play/pause, anterior/próxima, seek, volume, repetição e ordem aleatória. |
| Áudio | Decodificação FFmpeg, saída compartilhada e saída direta ALSA/WASAPI, informações do caminho do sinal. |
| Interface | Tema monocromático, tipografia Roboto, escala ajustável, capas ampliadas na visão de álbum, cor de destaque selecionável, modo compacto e tela cheia, interface em português. |
| Integração | MPRIS/D-Bus no Linux e comandos multimídia da janela no Windows. |
| Persistência | Banco SQLite e preferências locais, restauração de fila e posição. |

## Stack tecnológica e decisões

| Tecnologia | Responsabilidade | Motivo da escolha |
| --- | --- | --- |
| C++20 | Biblioteca, modelos, decodificação, motor e integração nativa. | Controle sobre dados PCM, buffers, threads e gerenciamento de recursos. |
| Qt 6.4+ | Objetos, sinais, slots, modelos, threads, sistema de arquivos e interface desktop. | Uma base multiplataforma com integração nativa e APIs consistentes. |
| QML / Qt Quick | Janelas, componentes visuais, listas e navegação. | Interface declarativa e reutilização de componentes sem duplicar a UI entre plataformas. |
| Qt Quick Controls 2 | Controles, menus, diálogos e estilo Fusion. | Controles acessíveis e personalizáveis com comportamento consistente. |
| Qt Concurrent | Trabalhos de varredura e preparação de áudio. | Tarefas pesadas podem ocorrer fora da thread da interface. |
| Qt Multimedia / QAudioSink | Saída compartilhada e descoberta de dispositivos. | Integração com as APIs de áudio suportadas pelo Qt e o dispositivo padrão do sistema. |
| FFmpeg / libavformat | Abertura, identificação de streams e demultiplexação. | Um conjunto amplo de contêineres e formatos locais. |
| FFmpeg / libavcodec | Decodificação para amostras PCM. | Suporte a codecs com e sem perdas, incluindo FLAC e ALAC. |
| FFmpeg / libavutil e libswresample | Utilitários, formatos de amostras, conversão e resampling quando necessário. | Adaptação de formatos e preservação de amostras nos caminhos compatíveis. |
| TagLib | Leitura de tags e metadados do acervo. | API especializada para metadados musicais. |
| SQLite 3 / FTS5 | Catálogo, pesquisa textual, filas e playlists. | Banco embarcado, transações e índice textual sem serviço externo. |
| ALSA | Saída direta Linux (`hw:`). | Acesso ao dispositivo PCM com negociação explícita de taxa e formato. |
| WASAPI / Core Audio | Saída exclusiva Windows. | Acesso aos endpoints de renderização e negociação exclusiva de PCM. |
| D-Bus / MPRIS | Integração com controles de mídia no Linux. | Suporte aos controles do ambiente desktop. |
| CMake e Ninja | Configuração e compilação Linux. | Detecção de dependências e compilação incremental. |
| Docker | Ambientes de build e teste. | Isolamento das dependências da máquina de desenvolvimento. |
| MinGW-w64 / UCRT64 / Wine | Build Windows a partir de Linux. | Compilação cruzada e execução das ferramentas de geração Qt do SDK Windows. |
| AppImage / SquashFS | Distribuição Linux. | Um arquivo executável que carrega bibliotecas e plugins necessários. |
| NSIS | Instalador Windows. | Instalação local por usuário, atalhos e desinstalação. |
| Qt Test / CTest | Testes automatizados. | Testes das operações reais de biblioteca e reprodução e integração com o build. |

### Arquitetura

```mermaid
flowchart TD
  UI[QML / Qt Quick] --> LIB[Library e Table]
  UI --> PLAYER[Player e fila]
  LIB --> SCAN[Varredura assíncrona]
  SCAN --> TAG[TagLib e FFmpeg]
  LIB --> DB[(SQLite / FTS5)]
  SCAN --> DB
  PLAYER --> DB
  PLAYER --> ENGINE[Engine em thread de áudio]
  ENGINE --> DEC[Decoder FFmpeg]
  DEC --> OUT[Output PCM]
  OUT --> SH[QAudioSink compartilhado]
  OUT --> ALSA[ALSA direto]
  OUT --> WASAPI[WASAPI exclusivo]
  SH --> DEVICE[Dispositivo de saída]
  ALSA --> DEVICE
  WASAPI --> DEVICE
```

A interface usa propriedades e métodos expostos por objetos C++ ao contexto QML. `Table` implementa `QAbstractListModel`, permitindo que as listas observem as alterações de dados através dos sinais do Qt. `Library` coordena as consultas, importações, capas e playlists, e `Player` mantém a fila, estado de reprodução e preferências. O `Engine` executa em uma `QThread` dedicada e prepara a próxima faixa de forma assíncrona. `Decoder` abre o stream de áudio, configura a conversão e entrega blocos PCM ao `Output`, que escreve no backend selecionado.

### Organização do código

| Caminho | Conteúdo |
| --- | --- |
| `src/main.cpp` | Inicialização Qt, contexto QML e abertura da janela. |
| `src/database.*` | SQLite, esquema, consultas parametrizadas e cache de capas. |
| `src/library.*` | Modelos de biblioteca, consultas, listas, favoritos e edição. |
| `src/scan.cpp` | Descoberta e importação de arquivos, tags, identificação de duplicatas e relocalização. |
| `src/decoder.*` | Demultiplexação, decodificação, seek e conversão de PCM. |
| `src/audio.*` | Estado do player, fila, pré-carregamento, controle e motor de áudio. |
| `src/output.*` | Descoberta e escrita nos backends Qt, ALSA e WASAPI. |
| `src/media.cpp` | Integrações de controles multimídia dos sistemas operacionais. |
| `ui/Main.qml` | Janela, navegação superior, pesquisa e atalhos. |
| `ui/Welcome.qml`, `ui/Browser.qml` | Tela inicial e visões da biblioteca. |
| `ui/Transport.qml`, `ui/Dialogs.qml` | Controles de reprodução e diálogos. |
| `ui/Btn.qml`, `ui/Cover.qml`, `ui/Glyph.qml`, `ui/Txt.qml`, `ui/Field.qml`, `ui/Bar.qml` | Componentes visuais reutilizáveis. |
| `ui.qrc` | Recursos incorporados no executável. |
| `tests/checks.cpp`, `tests/virtual.sh`, `tests/package-smoke.sh` | Casos de teste, áudio virtual e validação da interface do AppImage. |
| `packaging/` | Receitas de compilação e distribuição para Linux e Windows. |

## Guia de uso detalhado

### Instalação

Os binários pré-compilados e o arquivo `SHA256SUMS.txt` estão na página de [Releases](https://github.com/hidekimaesaka/hibiki/releases). Para verificar a integridade em Linux, baixe os dois binários e o arquivo de hashes na mesma pasta, depois execute `sha256sum -c SHA256SUMS.txt`. No Windows, execute `Get-FileHash .\Hibiki-Setup-x64.exe -Algorithm SHA256` no PowerShell e compare com o hash publicado. Escolha o arquivo correspondente ao sistema operacional. A versão inicial é para computadores x86-64. O AppImage é portátil e o instalador Windows instala os arquivos no perfil do usuário. O projeto pode ser compilado a partir do código seguindo as instruções de desenvolvimento mais abaixo.

No Linux, se o arquivo estiver na pasta Downloads, abra um terminal nessa pasta e execute `chmod +x Hibiki-x86_64.AppImage` e `./Hibiki-x86_64.AppImage`. A saída compartilhada requer um servidor de áudio compatível com PulseAudio. No Windows, execute `Hibiki-Setup-x64.exe`, conclua o instalador e abra Hibiki no menu Iniciar. O instalador pode exibir o aviso de arquivo sem assinatura digital. Para desinstalar use o desinstalador instalado com o aplicativo; no Linux, exclua o AppImage quando não precisar mais dele. O catálogo é armazenado separadamente.

### Fluxo recomendado para importar uma coleção

1. Organize suas músicas nas pastas que pretende manter no disco.
2. Abra Hibiki e clique em **Adicionar pasta**. Selecione a pasta principal do acervo; a varredura percorre as subpastas.
3. Aguarde a importação dos metadados. Use **Biblioteca**, **Álbuns** e **Artistas** no cabeçalho. O menu de opções (⋯) dá acesso a músicas, pastas, favoritos e playlists.
4. Use o ícone de lupa no topo para abrir a pesquisa e filtrar a visão atual. Alterne os filtros de qualidade/formatos e as opções de ordenação quando estiverem disponíveis.
5. Dê duplo clique em uma faixa ou abra um álbum e clique em **Reproduzir**. A faixa atual aparece na barra inferior.
6. Use o menu de uma faixa para ver detalhes, editar metadados locais, adicioná-la à fila ou a uma playlist. Use o coração para marcar ou desmarcar favoritas.

Para arquivos soltos, use **Escolher arquivos**. Também é possível arrastar arquivos e diretórios para a janela. Para atualizar tags e capas após editar externamente, pressione F5. A varredura periódica acompanha mudanças nas pastas cadastradas.

### Playlists, coleções e fila

Uma playlist mantém referências às faixas do seu catálogo e sua ordem. No menu (⋯) do cabeçalho, abra **Playlists e coleções → Criar playlist**, preencha o nome e opcionalmente a descrição, capa e pasta. O editor oferece uma opção de coleção virtual. Para adicionar músicas, use o menu da faixa ou a ação de adicionar o álbum completo. A ordenação manual é habilitada na ordem padrão, com pesquisa e filtros limpos. O menu de playlist oferece duplicação, edição, exportação e remoção. A fila é a ordem imediata de reprodução e pode ser reordenada independentemente da playlist. O arquivo M3U8 permite transportar referências entre players, enquanto o banco local preserva os detalhes próprios do Hibiki.

### Tamanho da fonte

Abra **Configurações** pelo menu (⋯) ou com Ctrl + ,. Na opção **Tamanho da fonte**, arraste o controle ou use **A−** e **A+** para ajustar de 40% a 100% do tamanho original. O padrão é 50%; o botão **Restaurar** volta a esse valor. A prévia e a interface são atualizadas imediatamente e a escolha é salva nas preferências locais. Textos pequenos preservam o mínimo de 11 pixels. O cabeçalho e a barra de reprodução acompanham a escala, com dimensões e ícones proporcionais. A família Roboto é incorporada ao aplicativo para que a aparência seja consistente entre Linux e Windows.

![Controle de tamanho da fonte](docs/images/hibiki-configuracoes.png)

### Teclas e controles

| Atalho | Ação |
| --- | --- |
| Espaço | Reproduzir ou pausar quando o campo de pesquisa/editor não está ativo. |
| Ctrl + → | Próxima faixa. |
| Ctrl + ← | Faixa anterior. |
| Ctrl + O | Importar arquivos. |
| Ctrl + N | Criar playlist ou coleção. |
| Ctrl + F | Focar a pesquisa. |
| Ctrl + , | Abrir configurações. |
| F5 | Atualizar arquivos e capas. |
| F11 | Alternar tela cheia. |
| Esc | Sair da tela cheia. |

Na barra inferior, os ícones permitem alterar a ordem aleatória, repetição, volume, acessar a fila, verificar o caminho do sinal e alternar visualizações. O modo compacto mantém os controles de reprodução disponíveis com uma janela menor.

## Áudio e caminho do sinal

| Formato | Família | Observações |
| --- | --- | --- |
| FLAC | Sem perdas | Adequado ao acervo PCM de alta resolução. |
| ALAC | Sem perdas | Geralmente armazenado em contêiner M4A. |
| WAV / AIFF PCM | Sem compressão | Taxa, canais e profundidade variam conforme o arquivo. |
| MP3 | Com perdas | Decodificação para PCM. |
| AAC | Com perdas | Pode aparecer em M4A. |
| Vorbis | Com perdas | Normalmente em contêiner Ogg. |
| Opus | Com perdas | Normalmente em Ogg ou outros contêineres compatíveis. |

A taxa de amostragem indica quantas amostras por segundo são entregues, a profundidade em bits descreve a representação das amostras PCM e o bitrate representa a taxa de dados do arquivo. A qualidade final depende igualmente da fonte, do caminho de saída e do equipamento.

### Saída compartilhada e direta

| Propriedade | Compartilhada | Direta (ALSA/WASAPI) |
| --- | --- | --- |
| Backend | Qt QAudioSink e servidor de áudio do sistema | Dispositivo ALSA `hw:` ou endpoint WASAPI exclusivo |
| Volume no Hibiki | Ajustável | Ganho fixo em 100% |
| Conversão de taxa/canais | Pode ocorrer | Formato de origem negociado com o dispositivo |
| Disponibilidade | Compartilhamento com outros aplicativos | Pode falhar com dispositivo ocupado ou formato incompatível |
| Preservação PCM indicada | Depende do caminho, indicador específico reservado à saída direta | Exige fonte inteira sem perdas de 16/24 bits e cópia sem resampling |

Para usar uma saída direta, diminua o volume físico do DAC/amplificador, abra **Configurações**, selecione o dispositivo ALSA ou WASAPI e confirme a ativação. Comece com uma faixa de formato suportado. Durante a reprodução, abra o ícone **Caminho do sinal** e confira origem, formato de saída e backend. Se houver erro, volte à saída padrão. A precisão do PCM entregue pelo software é distinta das etapas digitais e analógicas posteriores do hardware.

### Banco de dados e privacidade

O catálogo usa WAL (Write-Ahead Logging), queries parametrizadas, índices por álbum e fingerprint, e FTS5 para pesquisa. O índice textual usa `unicode61` com remoção de diacríticos. As tabelas `tracks`, `roots`, `covers`, `lists`, `entries`, `history` e `queue` registram o catálogo, pastas monitoradas, capas, listas, histórico e fila. As tags editadas pela interface pertencem ao catálogo; os arquivos musicais são preservados. O mecanismo de busca de arquivos movidos usa tamanho e amostras do conteúdo e exige correspondência única. Os dados de usuários que utilizaram o protótipo chamado Sonora são reutilizados no caminho anterior, preservando as referências absolutas das capas e importando as preferências existentes quando ausentes nas novas configurações.

### Solução de problemas

| Sintoma | Procedimento |
| --- | --- |
| AppImage sem permissão de execução | Execute `chmod +x Hibiki-x86_64.AppImage`. |
| Erro de montagem FUSE | Execute `./Hibiki-x86_64.AppImage --appimage-extract-and-run`. |
| Janela preta em Wayland | O AppImage seleciona o backend por software automaticamente. Remova uma configuração externa de `QT_QUICK_BACKEND` se estiver forçando RHI. |
| Erro de biblioteca glibc | Use um sistema compatível com Ubuntu 24.04/glibc 2.39 ou compile no sistema de destino. |
| Áudio indisponível | Selecione o dispositivo padrão e verifique a saída do sistema. |
| Saída direta ocupada | Feche os programas que usam o dispositivo ou selecione a saída compartilhada. |
| Formato direto incompatível | Teste outra faixa suportada ou volte à saída compartilhada. |
| Música movida ou disco desconectado | Reconecte o disco ou importe a pasta nova e consulte arquivos ausentes. |
| Capa ou metadado desatualizado | Pressione F5 ou use o editor local. |
| Reordenação de playlist desabilitada | Limpe pesquisa e filtros e volte à ordem padrão. |

Para reportar um problema, abra uma [issue](https://github.com/hidekimaesaka/hibiki/issues) com versão, sistema, ambiente gráfico, passos de reprodução e mensagens de erro quando disponíveis. Se for um problema de áudio, informe formato, taxa, profundidade, dispositivo e backend utilizado. Remova caminhos pessoais ou outros dados sensíveis antes de compartilhar logs.

## Abrir

No Linux, execute o AppImage dentro da pasta do projeto.

```sh
chmod +x dist/Hibiki-x86_64.AppImage
./dist/Hibiki-x86_64.AppImage
```

Se o sistema não permitir a montagem com FUSE, use `./dist/Hibiki-x86_64.AppImage --appimage-extract-and-run`. O pacote foi construído no Ubuntu 24.04 e requer um sistema compatível com glibc 2.39 ou superior, ambiente gráfico e serviço de som compatível com PulseAudio para a saída compartilhada. O PipeWire com suporte a PulseAudio funciona nessa configuração.

Em sessões Wayland, o AppImage usa renderização por software para evitar janelas pretas em combinações incompatíveis de Qt e drivers gráficos. Para experimentar a aceleração gráfica, execute `QT_QUICK_BACKEND=rhi ./dist/Hibiki-x86_64.AppImage`.

No Windows, abra `dist/Hibiki-Setup-x64.exe`. O instalador local por usuário cria um atalho no menu Iniciar. O pacote não tem assinatura digital. A saída exclusiva depende do driver e das permissões do dispositivo.

## Primeiro uso

1. Em **Adicionar pasta**, escolha o diretório com suas músicas. Para importar arquivos específicos, use **Escolher arquivos**. Também é possível arrastar músicas, pastas ou uma playlist M3U8 para a janela.
2. Abra um álbum e clique em **Reproduzir**. Clique duas vezes em uma faixa para tocar a partir dela. O ícone de coração alterna os favoritos. O menu da faixa permite editar dados locais, ver detalhes, adicionar à fila ou a uma playlist.
3. Use **Playlists e coleções → Criar playlist** no menu (⋯) do cabeçalho para criar uma playlist com nome, capa, descrição e pasta. Coleções virtuais usam a mesma estrutura, com ícone de pasta. Para adicionar o álbum inteiro, abra o álbum, limpe os filtros e clique no botão de lista com **+**. Use a alça à esquerda para reordenar faixas na ordem padrão, sem filtros. O menu no topo também exporta M3U8 com caminhos relativos quando possível.
4. Em **Configurações**, escolha a cor e a saída. O ícone de ondas na barra inferior mostra o caminho do sinal durante a reprodução. O ícone de tela cheia na barra de reprodução amplia a capa da faixa.

Atalhos disponíveis incluem Espaço para reproduzir ou pausar, Ctrl + setas para navegar, Ctrl + O para importar, Ctrl + N para criar playlist, Ctrl + F para pesquisar na visão atual, F5 para reler arquivos e capas e F11 para tela cheia. O Linux integra controles via MPRIS. O Windows trata comandos multimídia enviados à janela.

### Biblioteca e privacidade

- A varredura das pastas ocorre na abertura e a cada minuto. Para interromper o monitoramento, use **Configurações**. Remover a playlist ou parar o monitoramento preserva as músicas. O app não move arquivos físicos.
- As capas podem vir de metadados, arquivos `cover.*`, `folder.*` ou `front.*`, ou de uma escolha manual. Imagens JPG, PNG e WebP são armazenadas como cópias JPEG e miniaturas. Imagens avulsas são selecionadas no editor da playlist ou do álbum.
- Faixas ausentes continuam nas listas. Reimporte a nova pasta após mover os arquivos. A recuperação usa tamanho e amostras do conteúdo quando a correspondência é única e o caminho antigo desapareceu. Duplicatas são sugestões. Cópias recodificadas ou com novas tags podem exigir nova importação.
- O catálogo SQLite, a fila e as capas ficam em `~/.local/share/Hibiki/Hibiki/` no Linux e `%LOCALAPPDATA%\Hibiki\Hibiki\` no Windows, salvo personalização do sistema. Preferências usam QSettings. Para fazer backup, feche o player e copie a pasta de dados e o acervo separadamente. A fila e a posição são restauradas em pausa após uma saída normal.
- M3U8 transporta a ordem e os caminhos das músicas. Capas e descrições ficam no banco do app. Referências remotas e itens que não puderam ser importados são ignorados.

### Reprodução e limites

O FFmpeg decodifica FLAC, ALAC, PCM WAV/AIFF, MP3, AAC, Vorbis e Opus. A saída compartilhada usa QAudioSink e pode ajustar canais, taxa e volume. As informações da interface descrevem o formato que o app entrega. O sistema operacional e o DAC podem aplicar processamento adicional.

A saída direta usa ALSA `hw:` ou WASAPI exclusivo em mono ou estéreo. **Reduza o volume no amplificador ou DAC antes de ativá-la.** O ganho digital fica fixo em 100%. Se o dispositivo não aceitar o formato ou estiver ocupado, escolha a saída compartilhada. O indicador de PCM preservado exige caminho direto, fonte inteira sem perdas de 16 ou 24 bits e cópia das amostras sem resampling. Não certifica a eletrônica do DAC. Frequências de 192/384 kHz e PCM de 32 bits dependem de suporte do dispositivo. A transição entre formatos que exigem reabrir a saída pode ter uma pausa. Arquivos com perdas dependem dos metadados de atraso do codificador.

## Desenvolvimento

A interface está em `ui`, a biblioteca e os mecanismos de áudio em `src`. O banco usa SQLite com FTS5 e o leitor combina TagLib e FFmpeg. A compilação usa CMake, Ninja, Qt 6.4 ou superior com Quick, Controls, Multimedia, Concurrent, Widgets, DBus no Linux e Test. O Dockerfile lista os pacotes necessários. Para um ambiente já configurado, use os comandos abaixo.

```sh
cmake -S . -B build -G Ninja -DCMAKE_BUILD_TYPE=Release
cmake --build build --parallel 6
ctest --test-dir build --output-on-failure
```

Os testes geram arquivos temporários com o executável ffmpeg. O cenário de saída compartilhada só é ativado pelo ambiente de áudio virtual. O teste direto no Linux usa a saída de arquivo ALSA e compara o PCM de duas faixas com a decodificação de referência. A carga de 50 mil registros testa a pesquisa, sem gerar 50 mil arquivos de áudio.

### Pacote Linux e testes em contêiner

Execute na raiz do projeto com Docker. O acesso à rede é necessário apenas para obter dependências de compilação.

```sh
docker build -t hibiki-builder:24.04 packaging
docker build -t hibiki-test -f packaging/Test.Dockerfile packaging
docker run --rm -u "$(id -u):$(id -g)" -v "$PWD:/src" -e HOME=/tmp hibiki-builder:24.04 cmake -B build-linux -G Ninja -DCMAKE_BUILD_TYPE=Release
docker run --rm -u "$(id -u):$(id -g)" -v "$PWD:/src" -e HOME=/tmp hibiki-builder:24.04 cmake --build build-linux --parallel 6
docker run --rm -u "$(id -u):$(id -g)" -v "$PWD:/src" -e HOME=/tmp hibiki-test bash tests/virtual.sh build-linux
docker run --rm -u "$(id -u):$(id -g)" -v "$PWD:/src" -e HOME=/tmp hibiki-builder:24.04 bash packaging/linux.sh build-linux/hibiki
```

Para testar o AppImage pronto, execute o teste de interface em um ambiente isolado com Xvfb. Ele clica no botão **Adicionar pasta**, seleciona uma pasta com um FLAC gerado por FFmpeg, importa um segundo arquivo pelo diálogo de seleção, inicia a reprodução e verifica o cancelamento. As asserções consultam o catálogo SQLite e verificam o processo e os logs.

```sh
docker run --init --rm -u "$(id -u):$(id -g)" -v "$PWD:/src" -e HOME=/tmp hibiki-test bash tests/package-smoke.sh
```

O módulo `Qt.labs.folderlistmodel` é incluído explicitamente nos dois pacotes porque os diálogos de arquivos e pastas do Qt dependem dele. A aparência Fusion usa a paleta escura do aplicativo.

O script verifica o SHA-256 do runtime do AppImage. Caso o lançamento contínuo mude, confira o hash no projeto oficial antes de atualizar o valor em `packaging/linux.sh`.

### Instalador Windows por compilação cruzada

Use Docker, Node.js 22, curl e GNU tar com zstd em Linux. O SDK é obtido do repositório MSYS2 UCRT64 com verificação SHA-256 de cada pacote. O processo usa as ferramentas Qt do Windows via Wine, MinGW-w64 e NSIS. Use um diretório de trabalho separado do código.

```sh
hibiki_sdk=$(mktemp -d)
node packaging/windows/download.mjs "$hibiki_sdk"
docker build -t hibiki-windows:trixie packaging/windows
docker run --init --rm -u "$(id -u):$(id -g)" -v "$PWD:/src" -v "$hibiki_sdk:/work" -e HOME=/tmp -e WINEDLLOVERRIDES=mscoree,mshtml= hibiki-windows:trixie xvfb-run -a bash packaging/windows/build.sh
docker run --init --rm -u "$(id -u):$(id -g)" -v "$PWD:/src" -v "$hibiki_sdk:/work" -e HOME=/tmp hibiki-windows:trixie bash packaging/windows/package.sh
```

Para testar a janela fora da tela, configure `HIBIKI_PREVIEW=ON` no CMake ou passe `PREVIEW=1` aos dois scripts de Windows. As versões finais são construídas com essa opção desligada.

A validação para uma versão estável deve incluir a execução em hardware de destino, incluindo troca de taxa, saída ocupada, desconexão, reconexão e áudio de alta resolução em ambos os sistemas.

## Validação e estado da versão

A versão 0.2.1 ajusta a tipografia da interface monocromática do Hibiki. Os testes automatizados abrangem importação, atualização e relocalização de arquivos, listas, favoritos, decodificação, transição gapless, reprodução compartilhada em saída virtual e pesquisa em 50 mil registros. O caso opcional de preview usa uma fixture local quando configurada. O cenário de integração no Linux usa PulseAudio virtual e um dispositivo ALSA de arquivo. O AppImage foi aberto no KDE Wayland com renderização por software. O teste de interface do pacote usa Xvfb e arquivos de áudio sintéticos para verificar importação por pasta, seleção de arquivo, reprodução e cancelamento. O Windows é compilado de forma cruzada; a execução em um PC Windows e a saída exclusiva em DAC real ainda requerem validação.

## Dependências e distribuição

O projeto usa bibliotecas de terceiros. Os respectivos projetos mantêm suas próprias licenças e condições de distribuição. A família Roboto foi obtida do pacote Ubuntu `fonts-roboto-unhinted` e os avisos de licença estão em `ui/fonts/Roboto-COPYRIGHT.txt` e `ui/fonts/Roboto-LICENSE.txt`. As receitas de build registram os componentes empacotados e suas origens: Ubuntu 24.04, repositório MSYS2 UCRT64 e runtime AppImage. A versão inicial não especifica uma licença própria para o código Hibiki. Os pacotes incluem avisos de licença e listagens das versões do ambiente de compilação nos diretórios `usr/share/licenses/` (AppImage extraído) e `licenses/` (instalação Windows).

- Qt: https://www.qt.io/
- FFmpeg: https://ffmpeg.org/
- TagLib: https://taglib.org/
- SQLite: https://sqlite.org/
- ALSA: https://www.alsa-project.org/
- AppImage: https://appimage.org/
- MSYS2: https://www.msys2.org/
- NSIS: https://nsis.sourceforge.io/
