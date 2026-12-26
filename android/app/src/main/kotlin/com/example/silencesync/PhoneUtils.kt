package com.example.silencesync

object PhoneUtils {
    private val nonDigits = Regex("[^0-9]")

    fun normalizeDigits(number: String): String = number.replace(nonDigits, "")

    fun numbersMatch(num1: String, num2: String): Boolean {
        if (num1.isEmpty() || num2.isEmpty()) return false
        if (num1 == num2) return true
        val c1 = num1.takeLast(10)
        val c2 = num2.takeLast(10)
        if (c1.length >= 7 && c2.length >= 7) {
            return c1 == c2 || c1.endsWith(c2) || c2.endsWith(c1)
        }
        return false
    }
}
