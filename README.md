# Glorious TCC — Aplicativo

Aplicativo mobile desenvolvido em Flutter para gestão financeira e controle de estoque, utilizando a abordagem **offline-first**. O aplicativo permite registrar e consultar informações localmente, mesmo sem conexão com a internet, e sincronizar os dados com uma API quando a conexão estiver disponível.

## Tecnologias utilizadas

- **Flutter e Dart:** desenvolvimento do aplicativo.
- **SQLite (sqflite):** armazenamento local dos dados.
- **Provider:** gerenciamento de estado e injeção de dependências.
- **Dio:** comunicação HTTP com a API.
- **GoRouter:** gerenciamento de rotas.
- **UUID:** identificação dos registros.
- **Flutter Secure Storage:** armazenamento seguro de informações, como tokens de autenticação.

## Estrutura do projeto

O código-fonte principal está organizado dentro de `lib/`, dividido em três áreas:

```text
lib/
├── app/
│   └── app_dependencies.dart
├── core/
│   ├── config/
│   ├── enums/
│   ├── errors/
│   ├── navigation/
│   ├── network/
│   ├── routes/
│   ├── services/
│   └── sync/
├── data/
│   └── database/
└── features/
    ├── auth/
    ├── categories/
    ├── dashboard/
    ├── financial/
    ├── home/
    ├── inventory/
    └── profile/
```

### Responsabilidade das pastas

| Pasta      | Responsabilidade                                                                          |
| ---------- | ----------------------------------------------------------------------------------------- |
| `app`      | Configuração das dependências da aplicação.                                               |
| `core`     | Recursos compartilhados, configurações, navegação, comunicação com a API e sincronização. |
| `data`     | Configuração e gerenciamento do banco de dados local.                                     |
| `features` | Funcionalidades organizadas por domínio da aplicação.                                     |

Dentro de `features`, cada funcionalidade possui suas próprias camadas, como `controllers`, `entities`, `pages`, `repositories` e `services`, conforme sua necessidade.

## Funcionamento offline-first

Os dados são armazenados inicialmente no banco SQLite do dispositivo. Dessa forma, as operações de gestão financeira e controle de estoque podem ser realizadas sem depender de uma conexão com a internet.

Os registros possuem identificadores UUID e informações de controle de sincronização, permitindo identificar alterações que ainda precisam ser enviadas ao servidor.

### Fluxo de sincronização

A sincronização é realizada em duas etapas:

1. **Push — envio:** o aplicativo identifica os registros pendentes e envia as alterações para a API. O servidor valida e processa os dados, retornando o resultado de cada operação.
2. **Pull — recuperação:** após o envio, o aplicativo consulta as alterações disponíveis no servidor e atualiza o banco local, utilizando um cursor para controlar os eventos já recebidos.

O envio ocorre antes da recuperação dos dados, evitando que alterações locais pendentes sejam ignoradas durante o processo.

A sincronização pode ser iniciada manualmente pelo aplicativo e também ocorre após a autenticação quando há conexão disponível.

## Configuração e execução

### Pré-requisitos

- Flutter SDK instalado.
- Dart SDK compatível com a versão exigida pelo projeto.
- API executando e acessível pelo dispositivo ou emulador.

### Instalação das dependências

Na raiz do projeto, execute:

```bash
flutter pub get
```

### Configuração da API

A URL padrão está definida em `lib/core/config/app_config.dart`:

```dart
static const String apiBaseUrl = String.fromEnvironment(
  'API_BASE_URL',
  defaultValue: 'http://10.0.2.2:8080/api/v1',
);
```

Para utilizar outra URL, execute o aplicativo informando o endereço da API:

```bash
flutter run --dart-define=API_BASE_URL=http://SEU_IP:8080/api/v1
```

O endereço `10.0.2.2` é utilizado para acessar a máquina hospedeira a partir do emulador Android. Em dispositivos físicos, utilize o endereço IP da máquina que está executando a API, desde que ambos estejam na mesma rede.

### Executar o aplicativo

```bash
flutter run
```

## Funcionalidades

- Autenticação e gerenciamento de sessão.
- Cadastro e gerenciamento de categorias financeiras.
- Registro de receitas e despesas.
- Cadastro e gerenciamento de produtos.
- Registro de movimentações de estoque.
- Armazenamento local das informações.
- Sincronização manual e após autenticação online.
- Recuperação de alterações armazenadas no servidor.
