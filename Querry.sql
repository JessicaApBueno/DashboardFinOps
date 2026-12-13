WITH base AS (

  SELECT

    DATE(ChargePeriodStart) AS data_uso,

    TRIM(CAST(ProviderName AS STRING)) AS provedor,

    COALESCE(
      NULLIF(TRIM(CAST(BillingAccountName AS STRING)), ''),
      CAST(BillingAccountId AS STRING)
    ) AS conta_faturamento,

    COALESCE(
      NULLIF(TRIM(CAST(SubAccountName AS STRING)), ''),
      CAST(SubAccountId AS STRING),
      'Sem Subconta'
    ) AS subconta_nome,

    CAST(SubAccountId AS STRING) AS subconta_id,

    CASE
      WHEN ServiceCategory IS NULL
        OR TRIM(CAST(ServiceCategory AS STRING)) = ''
        THEN 'Não Categorizado'

      WHEN LOWER(TRIM(CAST(ServiceCategory AS STRING))) = 'others'
        THEN 'Other'

      ELSE TRIM(CAST(ServiceCategory AS STRING))
    END AS categoria_servico,

    TRIM(CAST(ServiceName AS STRING)) AS servico,

    INITCAP(
      TRIM(CAST(ChargeCategory AS STRING))
    ) AS tipo_cobranca,

    COALESCE(
      INITCAP(TRIM(CAST(PricingCategory AS STRING))),
      'Não Informado'
    ) AS modelo_preco,

    COALESCE(
      NULLIF(TRIM(CAST(RegionName AS STRING)), ''),
      'Global / Não Aplicável'
    ) AS regiao,

    -- Valores financeiros sem substituição artificial de NULL

    SAFE_CAST(EffectiveCost AS NUMERIC)
      AS custo_efetivo,

    SAFE_CAST(BilledCost AS NUMERIC)
      AS custo_faturado,

    SAFE_CAST(ListCost AS NUMERIC)
      AS custo_tabela,

    -- Tags em formato JSON

    TO_JSON_STRING(Tags) AS tag_json_raw,

    -- Preserva o campo original

    Tags AS tags_json

  FROM `finops_focus.billing_focus_raw`

),

-- =====================================================
-- 2. NORMALIZAÇÃO DO JSON
-- Trata JSON, STRING contendo JSON e objetos vazios
-- =====================================================

json_parsed AS (

  SELECT
    *,

    SAFE.PARSE_JSON(tag_json_raw) AS parsed_once

  FROM base

),

json_normalized AS (

  SELECT
    *,

    CASE

      -- Quando Tags é STRING contendo JSON,
      -- remove a camada externa de serialização.

      WHEN JSON_TYPE(parsed_once) = 'string'
        THEN SAFE.PARSE_JSON(
          JSON_VALUE(parsed_once, '$')
        )

      ELSE parsed_once

    END AS parsed_tags

  FROM json_parsed

),

-- =====================================================
-- 3. CLASSIFICAÇÃO DAS TAGS
-- =====================================================

tagged AS (

  SELECT
    *,

    CASE

      WHEN parsed_tags IS NULL
        THEN TRUE

      WHEN JSON_TYPE(parsed_tags) != 'object'
        THEN TRUE

      WHEN COALESCE(
        ARRAY_LENGTH(JSON_KEYS(parsed_tags)),
        0
      ) = 0
        THEN TRUE

      ELSE FALSE

    END AS is_sem_tag,

    COALESCE(
      ARRAY_LENGTH(JSON_KEYS(parsed_tags)),
      0
    ) AS quantidade_chaves_tag

  FROM json_normalized

),

-- =====================================================
-- 4. INDICADORES FINANCEIROS E GOVERNANÇA
-- =====================================================

indicadores AS (

  SELECT

    *,

    -- Diferença entre preço de lista e custo efetivo.
    -- Calculada somente sobre cobranças Usage.

    CASE

      WHEN UPPER(tipo_cobranca) = 'USAGE'
        AND custo_tabela IS NOT NULL
        AND custo_efetivo IS NOT NULL

      THEN custo_tabela - custo_efetivo

      ELSE NULL

    END AS reducao_vs_preco_lista,

    -- Custo efetivo líquido das cobranças Usage

    CASE

      WHEN UPPER(tipo_cobranca) = 'USAGE'
        THEN custo_efetivo

      ELSE 0

    END AS custo_efetivo_usage_liquido,

    -- Gasto bruto positivo de Usage.
    -- Valores negativos não reduzem o denominador
    -- da cobertura de tags.

    CASE

      WHEN UPPER(tipo_cobranca) = 'USAGE'
        AND custo_efetivo IS NOT NULL

      THEN GREATEST(custo_efetivo, 0)

      WHEN UPPER(tipo_cobranca) = 'USAGE'
        THEN NULL

      ELSE 0

    END AS custo_efetivo_bruto_uso,

    -- Gasto sem tags somente em Usage

    CASE

      WHEN is_sem_tag
        AND UPPER(tipo_cobranca) = 'USAGE'
        AND custo_efetivo IS NOT NULL

      THEN GREATEST(custo_efetivo, 0)

      WHEN UPPER(tipo_cobranca) = 'USAGE'
        THEN NULL

      ELSE 0

    END AS custo_efetivo_sem_tag,

    -- Quantidade de linhas Usage sem tags

    CASE

      WHEN is_sem_tag
        AND UPPER(tipo_cobranca) = 'USAGE'
        THEN 1

      ELSE 0

    END AS qtd_linhas_sem_tag,

    -- Indicador de qualidade financeira

    CASE WHEN custo_tabela IS NULL
      THEN 1 ELSE 0
    END AS erro_list_cost,

    CASE WHEN custo_efetivo IS NULL
      THEN 1 ELSE 0
    END AS erro_effective_cost,

    CASE WHEN custo_faturado IS NULL
      THEN 1 ELSE 0
    END AS erro_billed_cost,

    -- Classificação explícita das cobranças

    CASE

      WHEN UPPER(tipo_cobranca) = 'USAGE'
        THEN 'Consumo'

      WHEN UPPER(tipo_cobranca) = 'PURCHASE'
        THEN 'Compra'

      WHEN UPPER(tipo_cobranca) = 'CREDIT'
        THEN 'Crédito'

      WHEN UPPER(tipo_cobranca) = 'TAX'
        THEN 'Imposto'

      WHEN UPPER(tipo_cobranca) = 'ADJUSTMENT'
        THEN 'Ajuste'

      ELSE 'Outros'

    END AS grupo_financeiro

  FROM tagged

)

-- =====================================================
-- 5. SAÍDA FINAL PARA O LOOKER STUDIO
-- =====================================================

SELECT

  data_uso,

  provedor,

  conta_faturamento,

  subconta_nome AS projeto_subconta,

  subconta_id,

  CONCAT(
    subconta_nome,
    ' (',
    COALESCE(provedor, 'Provedor não informado'),
    ')'
  ) AS projeto_subconta_provedor,

  categoria_servico,

  servico,

  tipo_cobranca,

  grupo_financeiro,

  modelo_preco,

  regiao,

  -- Indicadores financeiros originais

  custo_efetivo,

  custo_faturado,

  custo_tabela,

  -- Diferença de preço de lista e custo efetivo
  -- Restrita a Usage

  reducao_vs_preco_lista AS economia_descontos,

  reducao_vs_preco_lista,

  -- Indicadores de governança

  CASE
    WHEN is_sem_tag THEN 'Sem Tag'
    ELSE 'Com Tag'
  END AS status_tag,

  custo_efetivo_sem_tag,

  custo_efetivo_bruto_uso,

  custo_efetivo_usage_liquido,

  qtd_linhas_sem_tag,

  quantidade_chaves_tag,

  -- Qualidade dos dados

  erro_list_cost,

  erro_effective_cost,

  erro_billed_cost,

  -- Dados originais

  tag_json_raw,

  tags_json

FROM indicadores
