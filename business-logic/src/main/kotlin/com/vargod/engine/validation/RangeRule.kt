package com.vargod.engine.validation

import com.vargod.engine.ConstraintRule

/**
 * Числовой диапазон [min, max] (включая/исключая концы — через minExclusive/maxExclusive).
 *
 * До P2 эта логика была вшита в RuleValidationEngine.applyRangeCheck и не была
 * видна через ConstraintRuleRegistry — admin не мог получить список «доступные
 * типы правил». Теперь RANGE — обычное правило в реестре.
 *
 * Чтобы вписать «проверка одного поля» в API «check(values, params)», RANGE
 * читает имя проверяемого поля из params["field"] — это поле подставляет
 * RuleValidationEngine из Validator.targetField.
 */
class RangeRule : ConstraintRule {
    override fun type(): String = TYPE

    override fun paramsSchema(): RuleParamsSchema = SCHEMA

    override fun check(
        values: Map<String, Any>,
        params: Map<String, Any>,
    ): Boolean {
        val field = requiredField(params)
        val numeric = numericValue(values, field)
        val min = bound(params, "min")
        val max = bound(params, "max")
        require(min != null || max != null) { "RANGE validator must have at least 'min' or 'max'" }
        checkMinimum(field, numeric, min, params["minExclusive"] as? Boolean ?: false)
        checkMaximum(field, numeric, max, params["maxExclusive"] as? Boolean ?: false)
        return true
    }

    private fun requiredField(params: Map<String, Any>): String =
        params["field"] as? String
            ?: throw IllegalArgumentException("RANGE rule expects 'field' in params (auto-filled by engine)")

    private fun numericValue(
        values: Map<String, Any>,
        field: String,
    ): Double {
        val value = values[field] ?: throw IllegalArgumentException("Field '$field' is missing")
        return (value as? Number)?.toDouble()
            ?: throw IllegalArgumentException("Field '$field' must be numeric, got $value")
    }

    private fun bound(
        params: Map<String, Any>,
        key: String,
    ): Double? = (params[key] as? Number)?.toDouble()

    private fun checkMinimum(
        field: String,
        value: Double,
        min: Double?,
        exclusive: Boolean,
    ) {
        if (min == null) return
        val valid = if (exclusive) value > min else value >= min
        if (!valid) throw IllegalArgumentException("Field '$field' = $value violates min=$min (exclusive=$exclusive)")
    }

    private fun checkMaximum(
        field: String,
        value: Double,
        max: Double?,
        exclusive: Boolean,
    ) {
        if (max == null) return
        val valid = if (exclusive) value < max else value <= max
        if (!valid) throw IllegalArgumentException("Field '$field' = $value violates max=$max (exclusive=$exclusive)")
    }

    override fun validateParams(params: Map<String, Any>): List<String> {
        val baseErrors = super.validateParams(params).toMutableList()
        // Крос-полевая проверка: хотя бы один из min/max должен быть задан.
        if (params["min"] == null && params["max"] == null) {
            baseErrors += "RANGE requires at least one of 'min' or 'max'"
        }
        // Если оба заданы — min не должен превышать max.
        val min = (params["min"] as? Number)?.toDouble()
        val max = (params["max"] as? Number)?.toDouble()
        if (min != null && max != null && min > max) {
            baseErrors += "RANGE 'min' ($min) must not exceed 'max' ($max)"
        }
        return baseErrors
    }

    companion object {
        const val TYPE = "RANGE"

        private val SCHEMA =
            RuleParamsSchema(
                fields =
                    listOf(
                        RuleParamsSchema.FieldSpec(
                            "min",
                            RuleParamsSchema.ParamType.NUMBER,
                            required = false,
                            description = "Нижняя граница. Если не задана — диапазон не ограничен снизу.",
                        ),
                        RuleParamsSchema.FieldSpec(
                            "max",
                            RuleParamsSchema.ParamType.NUMBER,
                            required = false,
                            description = "Верхняя граница. Если не задана — диапазон не ограничен сверху.",
                        ),
                        RuleParamsSchema.FieldSpec(
                            "minExclusive",
                            RuleParamsSchema.ParamType.BOOLEAN,
                            required = false,
                            description = "Если true — нижняя граница строгая (>) вместо нестрогой (>=).",
                        ),
                        RuleParamsSchema.FieldSpec(
                            "maxExclusive",
                            RuleParamsSchema.ParamType.BOOLEAN,
                            required = false,
                            description = "Если true — верхняя граница строгая (<) вместо нестрогой (<=).",
                        ),
                    ),
            )
    }
}
