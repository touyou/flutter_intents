package com.example.app.generated

import androidx.annotation.RequiresApi
import androidx.appfunctions.AppFunctionDeclaration
import androidx.appfunctions.AppFunctionSerializable
import androidx.appfunctions.AppFunctionService
import androidx.appfunctions.AppFunctionServiceEntryPoint

/**
 * TAGGED_CLASS
 *
 * @param code TAGGED_CODE
 * @param legs TAGGED_LEGS
 */
@AppFunctionSerializable(isDescribedByKDoc = true)
data class ProbeTagged(
    val code: String,
    val legs: List<ProbeTaggedLeg>,
)

/**
 * TAGGED_LEG_CLASS
 *
 * @param stop TAGGED_STOP
 */
@AppFunctionSerializable(isDescribedByKDoc = true)
data class ProbeTaggedLeg(
    val stop: String,
)

/** INLINE_CLASS */
@AppFunctionSerializable(isDescribedByKDoc = true)
data class ProbeInline(
    /** INLINE_CODE */
    val code: String,
    /** INLINE_LEGS */
    val legs: List<ProbeInlineLeg>,
    /** INLINE_LEG */
    val leg: ProbeInlineLeg,
    /** INLINE_LEG_OR_NULL */
    val legOrNull: ProbeInlineLeg? = null,
    /** INLINE_LEGS_OR_NULL */
    val legsOrNull: List<ProbeInlineLeg>? = null,
    /** INLINE_TAGS */
    val tags: List<String>,
    /** INLINE_COUNTS */
    val counts: IntArray,
    /** INLINE_COUNTS_OR_NULL */
    val countsOrNull: IntArray? = null,
    /** INLINE_RATIOS */
    val ratios: DoubleArray,
    /** INLINE_FLAGS */
    val flags: BooleanArray,
)

/** INLINE_LEG_CLASS */
@AppFunctionSerializable(isDescribedByKDoc = true)
data class ProbeInlineLeg(
    /** INLINE_STOP */
    val stop: String,
)

@RequiresApi(36)
@AppFunctionServiceEntryPoint(
    serviceName = "ProbeAppFunctionService",
    appFunctionXmlFileName = "probe_app_functions",
)
abstract class ProbeFunctions : AppFunctionService() {
    /**
     * FUNCTION_TAGGED
     *
     * @param value PARAM_TAGGED
     */
    @AppFunctionDeclaration(isDescribedByKDoc = true)
    suspend fun tagged(value: ProbeTagged): String = value.toString()

    /**
     * FUNCTION_INLINE
     *
     * @param value PARAM_INLINE
     */
    @AppFunctionDeclaration(isDescribedByKDoc = true)
    suspend fun inlined(value: ProbeInline): String = value.toString()
}
