# Dicionário de dados — DW AdventureWorks (Star Schema)

Banco `adventureworks_dw`, schema `dw`. DDL em [`dags/sql/setup/`](../dags/sql/setup/), regras de
extração em [`dags/sql/extract/`](../dags/sql/extract/) e de carga em [`dags/sql/load/`](../dags/sql/load/).

Convenções:

- **PK** = chave primária; **FK** = chave estrangeira; **UK** = restrição `UNIQUE`; **DD** = dimensão degenerada.
- Toda dimensão tem uma **chave substituta** (`chave_*`, `SERIAL`), a **chave de negócio** da origem
  (`id_*`, `UNIQUE`, usada no upsert) e `data_atualizacao` (momento da última carga da linha).
- Toda dimensão tem o membro **−1** ("Desconhecido" / "Sem vendedor"), usado quando a chave de negócio
  não é encontrada ou é nula. Assim a fato nunca tem FK nula (exceto `chave_data_envio`).
- Dimensões são **SCD Tipo 1**: alteração na origem sobrescreve o valor anterior.
- Nomes de tabelas/colunas da origem estão no formato `schema.tabela.coluna` do AdventureWorks OLTP.

---

## dw.fato_vendas

**Grão:** uma linha por item de pedido de venda (`sales.salesorderdetail`).

| Coluna | Tipo | Chave | Descrição | Origem / regra |
|---|---|---|---|---|
| chave_venda | BIGSERIAL | PK | Identificador da linha no DW | Gerado no DW |
| chave_data_pedido | INTEGER | FK → dim_data | Data do pedido (AAAAMMDD) | `salesorderheader.orderdate` |
| chave_data_envio | INTEGER | FK → dim_data | Data de envio (nula se não enviado) | `salesorderheader.shipdate` |
| chave_data_vencimento | INTEGER | FK → dim_data | Data de vencimento | `salesorderheader.duedate` |
| chave_cliente | INTEGER | FK → dim_cliente | Cliente do pedido | lookup por `salesorderheader.customerid` |
| chave_produto | INTEGER | FK → dim_produto | Produto do item | lookup por `salesorderdetail.productid` |
| chave_vendedor | INTEGER | FK → dim_vendedor | Vendedor; −1 em vendas online | lookup por `salesorderheader.salespersonid` |
| chave_territorio | INTEGER | FK → dim_territorio | Território de venda | lookup por `salesorderheader.territoryid` |
| chave_promocao | INTEGER | FK → dim_promocao | Oferta especial aplicada ao item | lookup por `salesorderdetail.specialofferid` |
| chave_metodo_envio | INTEGER | FK → dim_metodo_envio | Método de envio | lookup por `salesorderheader.shipmethodid` |
| id_detalhe_pedido | INTEGER | DD, UK | Identificador do item; chave do upsert incremental | `salesorderdetail.salesorderdetailid` |
| numero_pedido | VARCHAR(20) | DD | Número do pedido | `'SO' \|\| salesorderheader.salesorderid` |
| canal_venda | VARCHAR(20) | DD | `Online` ou `Revenda` | `salesorderheader.onlineorderflag` |
| quantidade | INTEGER | | Quantidade vendida (aditiva) | `salesorderdetail.orderqty` |
| preco_unitario | NUMERIC(14,4) | | Preço unitário praticado (não aditiva) | `salesorderdetail.unitprice` |
| desconto_unitario_pct | NUMERIC(6,4) | | Desconto unitário, fração 0–1 (não aditiva) | `salesorderdetail.unitpricediscount` |
| valor_bruto | NUMERIC(16,4) | | Quantidade × preço (aditiva) | calculado na carga |
| valor_desconto | NUMERIC(16,4) | | Valor bruto × desconto (aditiva) | calculado na carga |
| valor_liquido | NUMERIC(16,4) | | Valor bruto − desconto; **receita** dos KPIs (aditiva) | calculado na carga |
| custo_total | NUMERIC(16,4) | | Quantidade × custo vigente na data do pedido (aditiva) | `production.productcosthistory.standardcost`; sem histórico → `product.standardcost` |
| valor_imposto | NUMERIC(16,4) | | Imposto do pedido rateado pelo valor líquido do item (aditiva) | `salesorderheader.taxamt` × líquido do item ÷ `subtotal` |
| valor_frete | NUMERIC(16,4) | | Frete do pedido rateado pelo valor líquido do item (aditiva) | `salesorderheader.freight` × líquido do item ÷ `subtotal` |
| dias_para_envio | INTEGER | | Dias entre pedido e envio (não aditiva) | `shipdate − orderdate` |
| data_modificacao_origem | TIMESTAMP | | Última alteração do item ou do cabeçalho na origem | `GREATEST(detail.modifieddate, header.modifieddate)` |
| data_carga | TIMESTAMP | | Momento da última carga da linha | `now()` na carga |

## dw.dim_data

Gerada por SQL (`generate_series`) de 01/01/2020 a 31/12/2030; não vem da origem. Usada em três papéis
na fato (pedido, envio, vencimento — *role-playing dimension*).

| Coluna | Tipo | Chave | Descrição |
|---|---|---|---|
| chave_data | INTEGER | PK | Data no formato AAAAMMDD |
| data_completa | DATE | UK | Data |
| dia | SMALLINT | | Dia do mês (1–31) |
| dia_semana | SMALLINT | | 1 = domingo … 7 = sábado |
| nome_dia_semana | VARCHAR(15) | | Domingo … Sabado |
| mes | SMALLINT | | Mês (1–12) |
| nome_mes | VARCHAR(15) | | Janeiro … Dezembro |
| ano_mes | CHAR(7) | | AAAA-MM |
| trimestre | SMALLINT | | Trimestre civil (1–4) |
| semestre | SMALLINT | | Semestre civil (1–2) |
| ano | SMALLINT | | Ano civil |
| fim_de_semana | BOOLEAN | | Verdadeiro para sábado e domingo |
| ano_fiscal | SMALLINT | | Ano fiscal AdventureWorks (inicia em 1º de julho) |
| trimestre_fiscal | SMALLINT | | Trimestre fiscal (jul–set = 1) |

## dw.dim_cliente

| Coluna | Tipo | Chave | Descrição | Origem / regra |
|---|---|---|---|---|
| chave_cliente | SERIAL | PK | Chave substituta | Gerada no DW |
| id_cliente | INTEGER | UK | Chave de negócio | `sales.customer.customerid` |
| nome_cliente | VARCHAR(150) | | Nome da loja ou da pessoa | `sales.store.name` ou `person.person.firstname + lastname` |
| tipo_cliente | VARCHAR(30) | | `Revenda (loja)` ou `Pessoa fisica` | `customer.storeid` preenchido → revenda |
| cidade | VARCHAR(100) | | Cidade do endereço principal | `person.address.city` |
| estado_provincia | VARCHAR(100) | | Estado/província | `person.stateprovince.name` |
| pais | VARCHAR(100) | | País | `person.countryregion.name` |
| data_atualizacao | TIMESTAMP | | Última carga da linha | `now()` na carga |

Marca d'água: `GREATEST` das `modifieddate` de customer, person, store e address.

## dw.dim_produto

| Coluna | Tipo | Chave | Descrição | Origem / regra |
|---|---|---|---|---|
| chave_produto | SERIAL | PK | Chave substituta | Gerada no DW |
| id_produto | INTEGER | UK | Chave de negócio | `production.product.productid` |
| nome_produto | VARCHAR(150) | | Nome do produto | `product.name` |
| numero_produto | VARCHAR(30) | | Código do produto | `product.productnumber` |
| cor | VARCHAR(30) | | Cor (`N/A` se nula) | `product.color` |
| tamanho | VARCHAR(10) | | Tamanho (`N/A` se nulo) | `product.size` |
| subcategoria | VARCHAR(100) | | Subcategoria | `production.productsubcategory.name` |
| categoria | VARCHAR(100) | | Categoria (Bikes, Components, Clothing, Accessories) | `production.productcategory.name` |
| linha_produto | VARCHAR(20) | | Estrada, Montanha, Touring, Padrao ou N/A | `product.productline` (R/M/T/S) |
| custo_padrao | NUMERIC(12,4) | | Custo padrão atual | `product.standardcost` |
| preco_tabela | NUMERIC(12,4) | | Preço de tabela atual | `product.listprice` |
| data_atualizacao | TIMESTAMP | | Última carga da linha | `now()` na carga |

Marca d'água: `GREATEST` das `modifieddate` de product, productsubcategory e productcategory.

## dw.dim_vendedor

| Coluna | Tipo | Chave | Descrição | Origem / regra |
|---|---|---|---|---|
| chave_vendedor | SERIAL | PK | Chave substituta (−1 = sem vendedor / venda online) | Gerada no DW |
| id_vendedor | INTEGER | UK | Chave de negócio | `sales.salesperson.businessentityid` |
| nome_vendedor | VARCHAR(150) | | Nome completo | `person.person.firstname + lastname` |
| cargo | VARCHAR(100) | | Cargo | `humanresources.employee.jobtitle` |
| cota_vendas | NUMERIC(14,2) | | Cota de vendas atual | `salesperson.salesquota` |
| comissao_pct | NUMERIC(6,4) | | Percentual de comissão (fração) | `salesperson.commissionpct` |
| data_atualizacao | TIMESTAMP | | Última carga da linha | `now()` na carga |

## dw.dim_territorio

| Coluna | Tipo | Chave | Descrição | Origem / regra |
|---|---|---|---|---|
| chave_territorio | SERIAL | PK | Chave substituta | Gerada no DW |
| id_territorio | INTEGER | UK | Chave de negócio | `sales.salesterritory.territoryid` |
| nome_territorio | VARCHAR(100) | | Nome do território | `salesterritory.name` |
| pais | VARCHAR(100) | | País do território | `person.countryregion.name` |
| grupo_territorio | VARCHAR(50) | | North America, Europe ou Pacific | `salesterritory."group"` |
| data_atualizacao | TIMESTAMP | | Última carga da linha | `now()` na carga |

## dw.dim_promocao

| Coluna | Tipo | Chave | Descrição | Origem / regra |
|---|---|---|---|---|
| chave_promocao | SERIAL | PK | Chave substituta | Gerada no DW |
| id_promocao | INTEGER | UK | Chave de negócio | `sales.specialoffer.specialofferid` |
| descricao | VARCHAR(255) | | Descrição da oferta | `specialoffer.description` |
| percentual_desconto | NUMERIC(6,4) | | Desconto da oferta (fração) | `specialoffer.discountpct` |
| tipo_promocao | VARCHAR(50) | | Tipo (ex.: Volume Discount) | `specialoffer.type` |
| categoria_promocao | VARCHAR(50) | | Público (Reseller, Customer…) | `specialoffer.category` |
| data_inicio | DATE | | Início da vigência | `specialoffer.startdate` |
| data_fim | DATE | | Fim da vigência | `specialoffer.enddate` |
| data_atualizacao | TIMESTAMP | | Última carga da linha | `now()` na carga |

## dw.dim_metodo_envio

| Coluna | Tipo | Chave | Descrição | Origem / regra |
|---|---|---|---|---|
| chave_metodo_envio | SERIAL | PK | Chave substituta | Gerada no DW |
| id_metodo_envio | INTEGER | UK | Chave de negócio | `purchasing.shipmethod.shipmethodid` |
| nome_metodo_envio | VARCHAR(100) | | Nome do método | `shipmethod.name` |
| taxa_base | NUMERIC(10,2) | | Taxa mínima de envio | `shipmethod.shipbase` |
| taxa_por_kg | NUMERIC(10,2) | | Taxa por unidade de peso | `shipmethod.shiprate` |
| data_atualizacao | TIMESTAMP | | Última carga da linha | `now()` na carga |

---

## Tabelas de controle (schema `ctrl`)

### ctrl.marca_dagua

| Coluna | Tipo | Chave | Descrição |
|---|---|---|---|
| tabela | VARCHAR(50) | PK | Nome lógico da extração (cliente, produto, vendedor, territorio, promocao, metodo_envio, vendas) |
| ultima_extracao_em | TIMESTAMP | | Maior `data_modificacao` já carregada (inicial: 1900-01-01) |
| atualizado_em | TIMESTAMP | | Quando a marca foi avançada |

### ctrl.log_etl

| Coluna | Tipo | Chave | Descrição |
|---|---|---|---|
| id_log | SERIAL | PK | Identificador do registro |
| dag_run_id | VARCHAR(250) | | Execução do Airflow que gerou o registro |
| tabela | VARCHAR(50) | | Tabela extraída |
| marca_anterior | TIMESTAMP | | Marca d'água antes da execução |
| marca_nova | TIMESTAMP | | Marca d'água após a execução |
| linhas_extraidas | INTEGER | | Linhas do delta extraídas da origem |
| executado_em | TIMESTAMP | | Momento do registro |

## Staging (schema `stg`)

As tabelas `stg.cliente`, `stg.produto`, `stg.vendedor`, `stg.territorio`, `stg.promocao`,
`stg.metodo_envio` e `stg.vendas` têm as mesmas colunas das consultas de extração (chaves de negócio,
atributos e `data_modificacao`), sem chaves nem restrições. São truncadas a cada execução e guardam
apenas o delta daquela execução.
