# AdventureWorks Data Warehouse

### Data Warehouse, ETL Incremental e Business Intelligence com PostgreSQL e Apache Airflow

Projeto de implementação de um Data Warehouse baseado na base AdventureWorks, utilizando arquitetura dimensional (Star Schema), processos de ETL incremental e orquestração com Apache Airflow.

O objetivo é transformar os dados operacionais de vendas em informações estruturadas para análise de desempenho comercial, acompanhamento de indicadores e apoio à tomada de decisão.

---

## 1. Visão geral

O projeto utiliza o banco AdventureWorks como fonte de dados operacional (OLTP) e realiza a integração das informações em um Data Warehouse (DW), organizado em um modelo dimensional.

O processo contempla:

- Extração incremental de dados da origem.
- Armazenamento temporário em tabelas de staging.
- Transformação e carga das dimensões.
- Carga da tabela fato de vendas.
- Controle de processamento por marca d'água (*watermark*).
- Validação de consistência entre origem e destino.
- Disponibilização de 10 indicadores de desempenho (KPIs).

## 2. Tecnologias utilizadas

| Tecnologia | Aplicação |
|---|---|
| PostgreSQL | Banco de dados OLTP e Data Warehouse |
| Apache Airflow 3.3.1 | Orquestração dos processos ETL |
| Python | Desenvolvimento das DAGs |
| SQL | Extração, transformação, carga e consultas analíticas |
| WSL2 / Ubuntu | Ambiente de execução local |
| Git / GitHub | Versionamento do projeto |
| PlantUML | Modelagem e documentação do Star Schema |

## 3. Arquitetura da solução

O fluxo de dados segue a seguinte estrutura:

```text
       ADVENTUREWORKS OLTP
          PostgreSQL
               |
               v
       APACHE AIRFLOW
               |
       ETL INCREMENTAL
               |
               v
          STAGING
          stg.*
               |
               v
       TRANSFORMAÇÃO
               |
       +-------+-------+
       |               |
       v               v
   DIMENSÕES        FATO VENDAS
    dw.dim_*         dw.fato_vendas
       |               |
       +-------+-------+
               |
               v
       DATA WAREHOUSE
               |
               v
          10 KPIs
          dw.vw_*
```

O Data Warehouse utiliza o modelo estrela, com dimensões relacionadas à tabela fato de vendas.

O controle do processamento é realizado por meio dos schemas `ctrl`, responsáveis pelo armazenamento das marcas d'água e dos registros de execução.

## 4. Estrutura do projeto

```text
adventureworks-data-warehouse/
│
├── config/
│
├── dags/
│   ├── aw_dw_01_setup.py
│   ├── aw_dw_02_etl_incremental.py
│   │
│   └── sql/
│       ├── setup/
│       ├── extract/
│       └── load/
│
├── data/
│
├── diagrams/
│   ├── star_schema.puml
│   └── star_schema.png
│
├── docs/
│   ├── dicionario_dados.md
│   ├── relatorio_tecnico.docx
│   └── prints/
│
├── oltp/
│   ├── 01_adventureworks_oltp.sql.gz
│   └── 02_ajustar_sequences.sql
│
├── plugins/
│
├── sql/
│   ├── kpis.sql
│   └── simular_alteracoes_oltp.sql
│
├── .env.example
├── .gitignore
├── docker-compose.yml
└── README.md
```

## 5. Modelo dimensional

O Data Warehouse utiliza uma arquitetura Star Schema.

A tabela fato centraliza as informações das vendas, enquanto as dimensões fornecem o contexto necessário para as análises.

Entre as dimensões implementadas estão:

- Dimensão de data.
- Dimensão de cliente.
- Dimensão de produto.
- Dimensão de vendedor.
- Dimensão de território.
- Dimensão de promoção.
- Dimensão de método de envio.

**Tabela fato:** `dw.fato_vendas`

**Granularidade:** uma linha por item de pedido de venda (`sales.salesorderdetail`).

![Modelo estrela do DW](diagrams/star_schema.png)

O dicionário de dados completo (colunas, tipos, chaves, descrição e origem no OLTP) está em
[`docs/dicionario_dados.md`](docs/dicionario_dados.md).

**Schemas utilizados:**

| Schema | Responsabilidade |
|---|---|
| `stg` | Armazenamento temporário dos dados extraídos |
| `dw` | Dimensões, tabela fato e indicadores |
| `ctrl` | Controle das marcas d'água e logs do ETL |

## 6. Como executar localmente com WSL2 (sem Docker)

O projeto foi executado em ambiente Ubuntu utilizando WSL2 no Windows, com PostgreSQL e Apache Airflow instalados diretamente no Linux.

> Para subir tudo com Docker, sem instalar PostgreSQL nem Airflow, veja a [seção 11](#11-execução-com-docker-alternativa-ao-wsl2).

### 6.1. Pré-requisitos

- Windows com WSL2 habilitado.
- Ubuntu instalado.
- Python 3.14.
- PostgreSQL.
- Apache Airflow 3.3.1.
- Provider PostgreSQL do Airflow.

### 6.2. Instalação do ambiente Python

Criar e ativar o ambiente virtual:

```bash
python3 -m venv ~/airflow_venv

source ~/airflow_venv/bin/activate
```

Instalar o Apache Airflow:

```bash
pip install "apache-airflow==3.3.1" \
--constraint "https://raw.githubusercontent.com/apache/airflow/constraints-3.3.1/constraints-3.14.txt"
```

Instalar o provider PostgreSQL:

```bash
pip install apache-airflow-providers-postgres
```

### 6.3. Configuração do PostgreSQL

Iniciar o serviço:

```bash
sudo service postgresql start
```

Criar os bancos necessários:

```sql
CREATE DATABASE adventureworks;
CREATE DATABASE adventureworks_dw;
CREATE DATABASE airflow;
```

Criar o usuário utilizado pelo Airflow:

```sql
CREATE USER airflow WITH PASSWORD 'SUA_SENHA';
```

Configurar as permissões do banco de metadados:

```sql
ALTER DATABASE airflow OWNER TO airflow;

\c airflow

GRANT ALL ON SCHEMA public TO airflow;
ALTER SCHEMA public OWNER TO airflow;
```

Configurar uma senha para o usuário PostgreSQL utilizado nas conexões do projeto:

```sql
ALTER USER postgres WITH PASSWORD 'SUA_SENHA';
```

As senhas devem ser definidas localmente e não devem ser publicadas no GitHub.

### 6.4. Importação do AdventureWorks OLTP

Na pasta raiz do projeto, descompactar o arquivo:

```bash
gunzip -k oltp/01_adventureworks_oltp.sql.gz
```

Importar os dados:

```bash
sudo -u postgres psql -d adventureworks \
-v ON_ERROR_STOP=1 \
-f oltp/01_adventureworks_oltp.sql
```

Ajustar as sequências:

```bash
sudo -u postgres psql -d adventureworks \
-v ON_ERROR_STOP=1 \
-f oltp/02_ajustar_sequences.sql
```

### 6.5. Configuração do Airflow

Definir o diretório e a conexão com o banco de metadados:

```bash
export AIRFLOW_HOME=~/airflow

export AIRFLOW__DATABASE__SQL_ALCHEMY_CONN="postgresql+psycopg2://airflow:SENHA@localhost:5432/airflow"
```

Inicializar as tabelas do Airflow:

```bash
airflow db migrate
```

Copiar as DAGs e os respectivos scripts SQL:

```bash
mkdir -p ~/airflow/dags

cp -r dags/*.py ~/airflow/dags/

cp -r dags/sql ~/airflow/dags/
```

### 6.6. Configuração das conexões

Na interface web do Airflow, acessar:

**Administração → Connections**

Cadastrar duas conexões do tipo PostgreSQL:

| Campo | `aw_oltp` | `aw_dw` |
|---|---|---|
| Connection Id | `aw_oltp` | `aw_dw` |
| Host | `127.0.0.1` | `127.0.0.1` |
| Database | `adventureworks` | `adventureworks_dw` |
| Login | `postgres` | `postgres` |
| Password | Senha local | Senha local |
| Port | `5432` | `5432` |

Os identificadores das conexões devem corresponder exatamente aos utilizados nas DAGs.

### 6.7. Inicialização dos serviços

O Airflow deve permanecer em execução enquanto as DAGs são utilizadas.

Abrir terminais Ubuntu separados, ativando o ambiente virtual e configurando as variáveis de ambiente em cada terminal.

Iniciar o servidor web:

```bash
airflow api-server --port 8080
```

Iniciar o Scheduler:

```bash
airflow scheduler
```

Iniciar o DAG Processor:

```bash
airflow dag-processor
```

Iniciar o Triggerer:

```bash
airflow triggerer
```

Acessar a interface:

http://localhost:8080

A autenticação depende da configuração local do Airflow.

## 7. Execução das DAGs

O projeto possui duas DAGs principais.

![DAGs no Airflow](docs/prints/lista_dags.png)

### DAG 01 — Setup do Data Warehouse

`aw_dw_01_setup`

Responsável pela criação da estrutura do Data Warehouse:

1. Criação dos schemas de controle e staging.
2. Criação da dimensão de data.
3. Criação das demais dimensões.
4. Criação da tabela fato.
5. Criação das views dos KPIs.

Executar inicialmente antes do processo de ETL.

![Fluxo da DAG aw_dw_01_setup](docs/prints/fluxo_setup.png)

### DAG 02 — ETL Incremental

`aw_dw_02_etl_incremental`

Responsável pela integração dos dados entre OLTP e DW.

O processo contempla:

1. Extração incremental das dimensões e vendas.
2. Armazenamento dos dados na staging.
3. Atualização das dimensões utilizando UPSERT (SCD Tipo 1).
4. Carga incremental da tabela fato.
5. Validação da reconciliação entre origem e destino.
6. Atualização das marcas d'água.
7. Registro das execuções em `ctrl.log_etl`.

A DAG utiliza `max_active_runs=1` para evitar execuções concorrentes que possam interferir na staging.

![Fluxo da DAG aw_dw_02_etl_incremental](docs/prints/fluxo_etl_incremental.png)

Dependências entre as tarefas:

```text
inicio ─► extrair_<dimensão> ─► carregar_dim_<dimensão>   (6 dimensões, em paralelo) ─┐
inicio ─► extrair_vendas ─────────────────────────────────────────────────────────────┴─► carregar_fato_vendas
carregar_fato_vendas ─► validar_reconciliacao ─► atualizar_marcas_dagua ─► fim
```

A fato só é carregada depois de todas as dimensões, para que o lookup das chaves substitutas encontre
os registros novos. A marca d'água só avança depois da validação.

## 8. Estratégia de ETL incremental

A estratégia utiliza o mecanismo de marca d'água (*watermark*).

A tabela `ctrl.marca_dagua` armazena a última data de modificação processada para cada tabela.

O processo funciona da seguinte maneira:

| Etapa | Descrição |
|---|---|
| Identificação | Consulta a última marca d'água processada |
| Extração | Busca registros modificados após a marca |
| Staging | Armazena temporariamente somente o delta |
| Transformação | Atualiza dimensões e dados da fato |
| Validação | Compara quantidade de itens e receita entre OLTP e DW |
| Controle | Atualiza as marcas d'água e registra a execução |

A marca d'água somente é atualizada após a conclusão da validação.

Os processos de UPSERT permitem o reprocessamento seguro dos registros já identificados.

**Limitações conhecidas:**

- Exclusões físicas na origem não são detectadas diretamente pelo mecanismo incremental.
- As dimensões utilizam SCD Tipo 1, sem preservação do histórico de alterações dos atributos.

## 9. Indicadores de desempenho (KPIs)

O Data Warehouse disponibiliza dez indicadores por meio de views SQL no schema `dw`.

| Nº | View | Indicador |
|---|---|---|
| 01 | `vw_kpi01_receita_mensal` | Receita líquida e quantidade de pedidos por mês |
| 02 | `vw_kpi02_ticket_medio` | Ticket médio por ano e canal |
| 03 | `vw_kpi03_margem_categoria` | Margem bruta por categoria |
| 04 | `vw_kpi04_crescimento_mensal` | Crescimento mensal da receita |
| 05 | `vw_kpi05_receita_territorio` | Receita e participação por território |
| 06 | `vw_kpi06_top10_produtos` | Dez produtos com maior receita |
| 07 | `vw_kpi07_desempenho_vendedor` | Receita, pedidos, ticket médio e ranking por vendedor |
| 08 | `vw_kpi08_taxa_desconto` | Taxa de desconto |
| 09 | `vw_kpi09_participacao_canal` | Participação dos canais Online e Revenda |
| 10 | `vw_kpi10_taxa_recompra` | Percentual de clientes recorrentes |

Para consultar os indicadores:

```bash
sudo -u postgres psql -d adventureworks_dw
```

Exemplo:

```sql
SELECT * FROM dw.vw_kpi01_receita_mensal;

SELECT * FROM dw.vw_kpi02_ticket_medio;

SELECT * FROM dw.vw_kpi03_margem_categoria;
```

O arquivo `sql/kpis.sql` reúne consultas para análise dos indicadores e dos registros de controle do ETL.

## 10. Validação e resultados obtidos

Durante a execução local do projeto, foram realizados os seguintes testes:

- Importação do banco AdventureWorks OLTP.
- Criação da estrutura dimensional.
- Execução completa das duas DAGs.
- Processamento das dimensões e da tabela fato.
- Validação da reconciliação entre origem e destino.
- Consulta dos dez KPIs.
- Segunda execução do ETL incremental.
- Simulação de inserções e alterações na origem e nova execução do ETL (seção 10.1).

**Resultados observados no ambiente de execução:**

| Indicador | Resultado |
|---|---:|
| Itens de venda no Data Warehouse | 121.317 |
| Receita líquida total | R$ 109.846.381,43 |
| Views de KPIs com registros | 10 |
| DAGs principais executadas com sucesso | 2 |

Na segunda execução do ETL, a quantidade de registros e a receita total permaneceram iguais aos valores anteriores:

- Antes: 121.317 itens.
- Depois: 121.317 itens.
- Receita antes: R$ 109.846.381,43.
- Receita depois: R$ 109.846.381,43.

Esses resultados demonstram que o reprocessamento foi concluído sem duplicação observável na tabela fato e sem alteração da receita total.

![Linhas extraídas por execução (ctrl.log_etl)](docs/prints/etl_historico_execucoes.png)

![Resumo das execuções incrementais](docs/prints/etl_resumo_incremental.png)

### 10.1. Teste de carga incremental com dados novos e alterados

Para comprovar que a ETL processa **somente** registros novos ou modificados, o script
[`sql/simular_alteracoes_oltp.sql`](sql/simular_alteracoes_oltp.sql) gera movimento na origem, em uma
única transação:

| Alteração na origem | Tabelas OLTP afetadas | Efeito esperado no DW |
|---|---|---|
| Novo pedido (cópia do pedido 43659, com 12 itens, data de hoje) | `salesorderheader`, `salesorderdetail` | 12 itens inseridos na fato |
| Quantidade de um item existente do pedido 43660 + 1 | `salesorderdetail` | 1 item atualizado na fato (sem duplicar) |
| Preço de tabela do produto 776 + 5% | `production.product` | 1 produto sobrescrito (SCD1) |
| Sobrenome do cliente 11000 | `person.person` | 1 cliente sobrescrito (SCD1) |

Executar na origem e, em seguida, disparar a DAG `aw_dw_02_etl_incremental`:

```bash
sudo -u postgres psql -d adventureworks -v ON_ERROR_STOP=1 -f sql/simular_alteracoes_oltp.sql
```

(Com Docker: `docker compose exec aw-oltp psql -U postgres -d adventureworks -f /sql/simular_alteracoes_oltp.sql`.)

Conferir as linhas extraídas por execução:

```sql
SELECT dag_run_id, tabela, linhas_extraidas, marca_anterior, marca_nova
FROM ctrl.log_etl
ORDER BY id_log DESC
LIMIT 7;
```

Resultado registrado em `ctrl.log_etl` (execuções de 04/11/2026):

| Tabela | 1ª execução (carga inicial) | 2ª (sem mudanças) | 3ª (após simulação) |
|---|---:|---:|---:|
| vendas (itens) | 121.317 | 0 | 13 |
| cliente | 19.820 | 0 | 1 |
| produto | 504 | 0 | 1 |
| vendedor | 17 | 0 | 0 |
| promocao | 16 | 0 | 0 |
| territorio | 10 | 0 | 0 |
| metodo_envio | 5 | 0 | 0 |
| **Total** | **141.689** | **0** | **15** |

Na 3ª execução foram extraídos 13 itens de venda (12 do pedido novo + 1 alterado) dos mais de 121 mil
existentes. Após a carga, origem e DW passaram a ter 121.329 itens e a tarefa `validar_reconciliacao`
foi concluída com sucesso, confirmando que o item alterado foi atualizado sem duplicação.

![Histórico de execuções da DAG incremental](docs/prints/grid_execucoes.png)

## 11. Execução com Docker (alternativa ao WSL2)

Com Docker não é preciso instalar PostgreSQL nem Airflow: o `docker-compose.yml` sobe todo o ambiente,
restaura o AdventureWorks automaticamente e já cria as conexões `aw_oltp` e `aw_dw` usadas pelas DAGs.

### 11.1. Pré-requisitos

- Docker Desktop (Windows/macOS) ou Docker Engine + Docker Compose v2 (Linux).
- Cerca de 6 GB de RAM livres para o Docker.
- Portas livres: `8080` (Airflow), `5433` (OLTP) e `5434` (DW).

### 11.2. Serviços

| Serviço | Imagem | Função | Porta no host |
|---|---|---|---|
| `aw-oltp` | postgres:16-alpine | Origem: AdventureWorks OLTP (banco `adventureworks`) | 5433 |
| `aw-dw` | postgres:16-alpine | Destino: Data Warehouse (banco `adventureworks_dw`) | 5434 |
| `postgres` | postgres:16-alpine | Metadados do Airflow | — |
| `airflow-init` | apache/airflow:3.3.1 | Migra o banco de metadados e cria o usuário admin (roda uma vez e encerra) | — |
| `airflow-apiserver` | apache/airflow:3.3.1 | Interface web e API | 8080 |
| `airflow-scheduler` | apache/airflow:3.3.1 | Agenda e executa as tarefas (LocalExecutor) | — |
| `airflow-dag-processor` | apache/airflow:3.3.1 | Lê as DAGs da pasta `dags/` | — |
| `airflow-triggerer` | apache/airflow:3.3.1 | Tarefas assíncronas | — |

Volumes montados: `./dags` nas DAGs do Airflow, `./oltp` no script de inicialização do `aw-oltp`
(restaura `01_adventureworks_oltp.sql.gz` e roda `02_ajustar_sequences.sql`) e `./sql` em `/sql` nos dois
bancos (scripts de KPIs e de simulação).

### 11.3. Configurar o `.env`

Na raiz do projeto, criar o `.env` a partir do modelo:

```bash
cp .env.example .env
```

Editar o `.env` e trocar todos os `CHANGE_ME`:

| Variável | Uso |
|---|---|
| `POSTGRES_USER`, `POSTGRES_PASSWORD`, `POSTGRES_DB` | Banco de metadados do Airflow |
| `AW_PASSWORD` | Senha do usuário `postgres` nos bancos `aw-oltp` e `aw-dw` |
| `AIRFLOW_API_SECRET_KEY`, `AIRFLOW_JWT_SECRET` | Chaves internas do Airflow (qualquer texto aleatório longo) |
| `AIRFLOW_FERNET_KEY` | Opcional. Vazio funciona; para gerar uma: `docker run --rm apache/airflow:3.3.1 python -c "from cryptography.fernet import Fernet; print(Fernet.generate_key().decode())"` |
| `_AIRFLOW_WWW_USER_USERNAME`, `_AIRFLOW_WWW_USER_PASSWORD` | Login da interface web do Airflow |

`AW_USER` e `AW_DB` são usados apenas na execução via WSL; no Docker o usuário é sempre `postgres` e os
bancos são `adventureworks` e `adventureworks_dw`.

No Linux, acrescentar `AIRFLOW_UID=$(id -u)` ao `.env` (`echo "AIRFLOW_UID=$(id -u)" >> .env`) para
evitar problemas de permissão na pasta `logs/`. No Windows e no macOS não é necessário.

O `.env` está no `.gitignore` e não deve ser publicado.

### 11.4. Subir o ambiente

```bash
docker compose up airflow-init
```

Aguardar a mensagem de que o usuário foi criado e o container `airflow-init` encerrar com código 0.

```bash
docker compose up -d
```

Na primeira subida o `aw-oltp` restaura o AdventureWorks, o que leva de 1 a 2 minutos. Acompanhar até
todos os serviços estarem `running` e o `aw-oltp` e o `aw-dw` aparecerem como `healthy`:

```bash
docker compose ps
```

O `airflow-scheduler` só inicia depois que os dois bancos estão `healthy`.

### 11.5. Executar as DAGs

1. Abrir http://localhost:8080 e entrar com o usuário e a senha definidos em
   `_AIRFLOW_WWW_USER_USERNAME` / `_AIRFLOW_WWW_USER_PASSWORD`.
2. As DAGs são criadas pausadas. Ativar (toggle) a **`aw_dw_01_setup`** e executá-la (▶). Ela cria os
   schemas `stg`, `dw` e `ctrl`, as dimensões, a fato e as views dos KPIs.
3. Ativar e executar a **`aw_dw_02_etl_incremental`**. A primeira execução é a carga completa
   (141.689 linhas, sendo 121.317 itens de venda).
4. Executar a `aw_dw_02_etl_incremental` de novo: deve extrair **0 linhas** em todas as tabelas.
5. Simular movimento na origem e executar a DAG mais uma vez:

   ```bash
   docker compose exec aw-oltp psql -U postgres -d adventureworks -f /sql/simular_alteracoes_oltp.sql
   ```

   Resultado esperado: `vendas` = 13, `produto` = 1, `cliente` = 1, demais = 0 (detalhes na seção 10.1).

### 11.6. Consultar os KPIs e o log da ETL

```bash
docker compose exec aw-dw psql -U postgres -d adventureworks_dw -f /sql/kpis.sql
```

Para abrir um terminal SQL no DW:

```bash
docker compose exec aw-dw psql -U postgres -d adventureworks_dw
```

Conexão por cliente externo (DBeaver, pgAdmin etc.):

| | Origem (OLTP) | Data Warehouse |
|---|---|---|
| Host | `localhost` | `localhost` |
| Porta | `5433` | `5434` |
| Banco | `adventureworks` | `adventureworks_dw` |
| Usuário | `postgres` | `postgres` |
| Senha | valor de `AW_PASSWORD` | valor de `AW_PASSWORD` |

### 11.7. Comandos úteis

```bash
docker compose ps                          # estado dos serviços
docker compose logs -f airflow-scheduler   # logs do scheduler
docker compose logs aw-oltp                # logs da restauração do OLTP
docker compose down                        # para os serviços (mantém os dados)
docker compose down -v                     # para e apaga os bancos (recomeça do zero)
```

### 11.8. Problemas comuns

| Sintoma | Causa / solução |
|---|---|
| DAGs falham ao conectar no banco | O `aw-oltp` ainda está restaurando. Esperar ficar `healthy` em `docker compose ps`. |
| `aw-oltp` não fica `healthy` | Ver `docker compose logs aw-oltp`. Na pasta `oltp/` deve haver apenas `01_adventureworks_oltp.sql.gz` e `02_ajustar_sequences.sql`; um `01_adventureworks_oltp.sql` descompactado (criado pelo `gunzip -k` da seção 6.4) faz a restauração rodar duas vezes e falhar. Apagar o arquivo e rodar `docker compose down -v` antes de subir de novo. |
| Mudança no `.env` não teve efeito | Recriar os containers: `docker compose down` e `docker compose up -d`. Senhas dos bancos só mudam com `down -v`, que apaga os dados. |
| Porta 8080, 5433 ou 5434 em uso | Parar o serviço que ocupa a porta ou, para o Airflow, definir `AIRFLOW_PORT` no `.env`. |
| Erro de permissão em `logs/` (Linux) | Definir `AIRFLOW_UID` no `.env` (seção 11.3). |

## 12. Origem dos dados

O banco AdventureWorks utilizado neste projeto foi baseado nos dados do AdventureWorks 2014 OLTP.

O arquivo compactado está disponível em:

`oltp/01_adventureworks_oltp.sql.gz`

A conversão da base para PostgreSQL utiliza como referência o projeto:

[AdventureWorks for PostgreSQL](https://github.com/lorint/AdventureWorks-for-Postgres)

## 13. Documentação e evidências

| Item | Onde está |
|---|---|
| Diagrama do modelo estrela | [`diagrams/star_schema.png`](diagrams/star_schema.png) (fonte PlantUML: [`star_schema.puml`](diagrams/star_schema.puml)) |
| Dicionário de dados | [`docs/dicionario_dados.md`](docs/dicionario_dados.md) |
| Código das DAGs | [`dags/aw_dw_01_setup.py`](dags/aw_dw_01_setup.py), [`dags/aw_dw_02_etl_incremental.py`](dags/aw_dw_02_etl_incremental.py) |
| Scripts de criação do DW | [`dags/sql/setup/`](dags/sql/setup/) (schemas e controle, dim_data, dimensões, fato) |
| Scripts de extração e carga | [`dags/sql/extract/`](dags/sql/extract/), [`dags/sql/load/`](dags/sql/load/) |
| Scripts SQL dos 10 KPIs | [`dags/sql/setup/04_views_kpis.sql`](dags/sql/setup/04_views_kpis.sql) (views) e [`sql/kpis.sql`](sql/kpis.sql) (consultas) |
| Simulação de carga incremental | [`sql/simular_alteracoes_oltp.sql`](sql/simular_alteracoes_oltp.sql) |
| Prints das DAGs no Airflow | [`docs/prints/`](docs/prints/): `lista_dags.png`, `fluxo_setup.png`, `fluxo_etl_incremental.png`, `grid_execucoes.png` |
| Evidências do log da ETL | [`docs/prints/`](docs/prints/): `etl_historico_execucoes.png`, `etl_resumo_incremental.png` |
| Relatório técnico | [`docs/relatorio_tecnico.docx`](docs/relatorio_tecnico.docx) |

---

## Autor - Gabriel Fiorio

Projeto acadêmico desenvolvido como atividade de estudo de Data Warehouse, ETL, modelagem dimensional e Business Intelligence.

**Repositório:** [github.com/gabfiorio/adventureworks-data-warehouse](https://github.com/gabfiorio/adventureworks-data-warehouse)
