import Foundation

// Run: xcrun swiftc native/App/NativeLatexFormatter.swift
//      native/Tests/LaTexFormatterTests.swift -o /tmp/latex-tests && /tmp/latex-tests
@main
enum LaTexFormatterTests {
    static func main() {
        var checks = 0
        var failures = 0
        func expect(_ source: String, _ expected: String, variables: [String] = [], functions: [String] = []) {
            checks += 1
            let actual = NativeLatexFormatter.format(source, variables: variables, functions: functions)
            if actual != expected {
                failures += 1
                print("FAIL \(String(reflecting: source)): expected \(String(reflecting: expected)), received \(String(reflecting: actual))")
            }
        }
        // Exact output captured from the original Qt LineParser exporter.
        expect("1+2\n=3", "$$ 1+2=3 $$")
        expect("2m->cm\n=200cm", "$$ 2m=200cm $$")
        expect("(a+b)/(c+d)", "$$ {a+b} \\over {c+d} $$")
        expect("a/b", "$$ a \\over b $$")
        expect("sin(0)", "$$ \\operatorname{sin}(0) $$", functions: ["sin"])
        expect("α π Ω", "$$ \\alpha  \\pi  \\Omega  $$")
        expect("foo\nbar", "$$ foo $$\n$$ bar $$")
        expect("v0+v10", "$$ v_{0}+v_{10} $$", variables: ["v0", "v10"])

        // Deliberate repairs of unsafe or mathematically misleading export.
        expect("", "")
        expect("  \n\r\n", "")
        expect("=3", "$$ =3 $$")
        expect("1/0\n=> Division durch null", "$$ 1 \\over 0 $$\n$$ \\text{=> Division durch null} $$")
        expect("sqrt(4)", "$$ \\sqrt{4} $$")
        expect("root3(8)", "$$ \\sqrt[3]{8} $$")
        expect("root2.5(32)", "$$ \\sqrt[2.5]{32} $$")
        expect("root2,5(32)", "$$ \\sqrt[2,5]{32} $$")
        expect("sqr(4)+root12(25)", "$$ \\sqrt{4}+\\sqrt[12]{25} $$")
        expect("sqr2", "$$ \\sqrt{2} $$")
        expect("sqrt2", "$$ \\sqrt{2} $$")
        expect("sin0", "$$ \\operatorname{sin}(0) $$", functions: ["sin"])
        expect("sqr2,25", "$$ \\sqrt{2,25} $$")
        expect("sqrt2.25^2", "$$ \\sqrt{2.25}^{2} $$")
        expect("sqrt1e-3", "$$ \\sqrt{1\\cdot 10^{-3}} $$")
        expect("sqr2", "$$ s_{qr2} $$", variables: ["sqr2"])
        expect("sin0", "$$ s_{in0} $$", variables: ["sin0"], functions: ["sin"])
        expect("sin0(x)", "$$ \\operatorname{sin0}(x) $$", functions: ["sin", "sin0"])
        expect("sqr2value+sin0suffix", "$$ sqr2value+sin0suffix $$")
        expect("sqrt((a+b)/(c+d))", "$$ \\sqrt{{a+b} \\over {c+d}} $$")
        expect("a/b/c", "$$ {a \\over b} \\over c $$")
        expect("a/b+c", "$$ {a \\over b}+c $$")
        expect("x=a/b", "$$ x={a \\over b} $$")
        expect("a/(b/c)", "$$ a \\over {b \\over c} $$")
        expect("x^12+s^-2", "$$ x^{12}+s^{-2} $$")
        expect("x^-2", "$$ x^{-2} $$")
        expect("x^(-2)", "$$ x^{-2} $$")
        expect("2^3^2", "$$ {2^{3}}^{2} $$")
        expect("x^2^3", "$$ {x^{2}}^{3} $$")
        expect("-2^2", "$$ -2^{2} $$")
        expect("sin(x)^2^3", "$$ {\\operatorname{sin}(x)^{2}}^{3} $$", functions: ["sin"])
        expect("sqrt(x)^2^3", "$$ {\\sqrt{x}^{2}}^{3} $$")
        expect("x^", "$$ x\\text{\\textasciicircum{}} $$")
        expect("sqrt(sin(x)^2)", "$$ \\sqrt{\\operatorname{sin}(x)^{2}} $$", functions: ["sin"])
        expect("root3(x^(-12))", "$$ \\sqrt[3]{x^{-12}} $$")
        expect("x^(n+1)", "$$ x^{n+1} $$")
        expect("1e-3", "$$ 1\\cdot 10^{-3} $$")
        expect("1e-3/2", "$$ 1\\cdot 10^{-3} \\over 2 $$")
        expect("1,234567890123456789+1.234567890123456789", "$$ 1,234567890123456789+1.234567890123456789 $$")
        expect("9007199254740993-9007199254740992\n=1", "$$ 9007199254740993-9007199254740992=1 $$")
        expect("sinus+myroot3+sqrVelocity", "$$ sinus+myroot3+sqrVelocity $$", functions: ["sin", "root", "sqr"])
        expect("arcsin(sin(x))", "$$ \\operatorname{arcsin}(\\operatorname{sin}(x)) $$", functions: ["sin", "arcsin"])
        expect("f_custom(x)", "$$ \\operatorname{f\\_custom}(x) $$", functions: ["f_custom"])
        expect("αv+v0", "$$ \\alpha _{v}+v_{0} $$", variables: ["αv", "v0"])
        expect("μ+ν+υ+Α", "$$ \\mu +\\nu +\\upsilon +\\mathrm{A} $$")
        expect("# + 50% & foo_bar", "$$ \\# + 50\\% \\& foo\\_bar $$")
        expect("{a;b}", "$$  \\{ a;b \\}  $$")
        expect("\\input{file}", "$$ \\backslash{}input \\{ file \\}  $$")
        expect("// a/b -> unchanged", "$$ \\text{// a/b -> unchanged} $$")
        expect("/* a/b\n still -> here */\n2+3\n=5", "$$ \\text{/* a/b} $$\n$$ \\text{ still -> here */} $$\n$$ 2+3=5 $$")
        expect("a/b // note", "$$ {a \\over b} \\text{// note} $$")
        expect("\"cost $50 & 20%\"", "$$ \\text{\"cost \\$50 \\& 20\\%\"} $$")
        expect("2m→cm\n=200cm", "$$ 2m=200cm $$")
        expect("2+3\r\n=5", "$$ 2+3=5 $$")

        let fragment = "$$ \\alpha +\\Omega  $$"
        let document = NativeLatexFormatter.document(fragment)
        checks += 1
        if !document.contains("\\usepackage{fontspec}") || !document.contains("\\usepackage{amsmath,amssymb}") ||
            NativeLatexFormatter.fragment(fromDocument: document) != fragment { failures += 1; print("FAIL full-document Unicode preamble/roundtrip") }
        checks += 1
        if NativeLatexFormatter.fragment(fromDocument: "plain fragment") != nil { failures += 1; print("FAIL non-document detection") }
        checks += 1
        let spaced = "\n\n" + fragment + "\n\n"
        if NativeLatexFormatter.fragment(fromDocument: NativeLatexFormatter.document(spaced)) != spaced { failures += 1; print("FAIL document roundtrip preserves edited blank lines") }
        checks += 1
        let complete = NativeLatexFormatter.format("1+2\n=3", options: .init(completeDocument: true))
        if !complete.contains("$$ 1+2=3 $$") || !complete.hasSuffix("\\end{document}\n") { failures += 1; print("FAIL complete document") }
        print("LaTeX formatter: \(checks) checks, \(failures) failures")
        exit(failures == 0 ? 0 : 1)
    }
}
