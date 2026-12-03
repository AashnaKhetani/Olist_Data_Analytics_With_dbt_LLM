
-- attribute normalization

{% macro clean_string(column_name, normalize_case=none) %}
    {%- set trimmed = "trim(cast(" ~ column_name ~ " as varchar))" -%}
    {%- if normalize_case == 'lower' -%}
        {%- set formatted = "strip_accents(lower(" ~ trimmed ~ "))" -%}
    {%- elif normalize_case == 'upper' -%}
        {%- set formatted = "upper(" ~ trimmed ~ ")" -%}
    {%- else -%}
        {%- set formatted = trimmed -%}
    {%- endif -%}

    case
        when lower({{ trimmed }}) in ('', 'null', 'n/a', 'na', 'nan', 'none', 'undefined', 'not_defined') then null
        else {{ formatted }}
    end
{% endmacro %}