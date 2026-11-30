pragma Singleton
import QtQuick
import Quickshell

// A tiny arithmetic parser for the launcher: + - * / % ^ ( ) and decimals. No eval.
Singleton {
    function looksLikeMath(s) { return /^[\d\s+\-*/().,%^x×÷]+$/.test(s) && /[+\-*/%^x×÷]/.test(s.replace(/^\s*-/, "")) && /\d/.test(s) }

    function evaluate(src) {
        const s = src.replace(/,/g, ".").replace(/[x×]/g, "*").replace(/÷/g, "/").replace(/\s+/g, "")
        let i = 0
        function peek() { return s[i] }
        function num() {
            let st = i
            while (i < s.length && /[\d.]/.test(s[i])) i++
            if (st === i) throw new Error("number")
            return parseFloat(s.slice(st, i))
        }
        function atom() {
            if (peek() === "(") { i++; const v = expr(); if (peek() !== ")") throw new Error(")"); i++; return v }
            if (peek() === "-") { i++; return -atom() }
            if (peek() === "+") { i++; return atom() }
            return num()
        }
        function pow() { let b = atom(); if (peek() === "^") { i++; return Math.pow(b, pow()) } return b }
        function term() {
            let v = pow()
            while (peek() === "*" || peek() === "/" || peek() === "%") {
                const o = s[i++], r = pow()
                v = o === "*" ? v * r : o === "/" ? v / r : v % r
            }
            return v
        }
        function expr() {
            let v = term()
            while (peek() === "+" || peek() === "-") { const o = s[i++], r = term(); v = o === "+" ? v + r : v - r }
            return v
        }
        try {
            const v = expr()
            if (i !== s.length || !isFinite(v)) return null
            return Math.abs(v) < 1e15 && Math.abs(v) > 1e-9 || v === 0 ? Math.round(v * 1e10) / 1e10 : v
        } catch (e) { return null }
    }
}
