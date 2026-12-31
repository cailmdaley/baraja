import Foundation

/// Playing a creature, said differently each time. Uses what is already on the table (lands, other copies,
/// companions) to build natural, varied Spanish sentences instead of repeating "Viene una loba." every turn.
extension Lengua {
    public enum Entrada: String, CaseIterable, Sendable {
        case viene          // Viene una loba.
        case veo            // Veo una loba.
        case aqui           // Aquí está la loba.
        case hay            // Hay una loba aquí.
        case tengo          // Tengo una loba.
        case nueva          // Tengo una loba nueva.
        case llamo          // Llamo a la loba. / Llamo al perro.
        case otra           // Llega otra loba. / Llega otro perro.
        case yaTengo        // Ya tengo dos lobas.
        case enLugar        // Hay una loba en el bosque.
        case saleDe         // Una loba sale del bosque.
        case espera         // La loba espera en el campo.
        case conOtra        // La loba viene con el perro.
        case dosJuntas      // Las dos lobas están en el bosque.
    }
    public struct Llegada: Sendable { public var entrada: Entrada, piezas: [Pieza], en: String }

    static let ver = ["veo", "ves", "ve", "vemos", "veis", "ven"]
    static let llamar = ["llamo", "llamas", "llama", "llamamos", "llamáis", "llaman"]
    static let esperar = ["espero", "esperas", "espera", "esperamos", "esperáis", "esperan"]

    /// Player `j` playing creature `c` (without `dos` or extra adjectives): picks a context-fitting phrase, never repeating `menos`.
    public static func llegada(_ c: Carta, _ p: Partida, _ j: Int, menos: Entrada? = nil, semilla: UInt64) -> Llegada {
        var azar = Azar(s: semilla)
        let lugares = p.jugadores[j].lugares.map { p.cat[$0.carta].carta }
        let lugar = lugares.randomElement(using: &azar)
        let copias = p.criaturas(j).filter { p.cat[$0.carta].carta.lema == c.lema }.count
        let esPlanta = c.subtipo == "planta"
        let companeros = p.criaturas(j).filter {
            let k = p.cat[$0.carta].carta
            return k.lema != c.lema && k.subtipo != "planta"
        }
        let comp = companeros.randomElement(using: &azar)

        let pueden = Entrada.allCases.filter { x in
            guard x != menos else { return false }
            switch x {
            case .viene, .veo, .aqui, .hay, .tengo, .nueva: return true
            case .llamo: return !esPlanta
            case .otra: return copias >= 1
            case .yaTengo: return copias >= 1 && copias + 1 < numeros.count
            case .enLugar: return lugar != nil
            case .saleDe, .espera: return lugar != nil && !esPlanta
            case .conOtra: return comp != nil && !esPlanta
            case .dosJuntas: return copias >= 1 && copias + 1 < numeros.count && lugar != nil && !esPlanta
            }
        }
        // Favor context-rich phrases (board/duplicate/land) over plain openers when available.
        let pesos = pueden.map { x -> Int in
            switch x {
            case .otra, .yaTengo, .dosJuntas, .conOtra, .saleDe, .espera, .enLugar: 3
            case .nueva, .llamo, .aqui, .veo, .tengo: 2
            case .viene, .hay: 1
            }
        }
        var k = Int.random(in: 0..<max(1, pesos.reduce(0, +)), using: &azar)
        var elegida = pueden.first ?? .viene
        for (x, w) in zip(pueden, pesos) { if k < w { elegida = x; break }; k -= w }
        return llegada(c, p, j, elegida, copias: copias, lugar: lugar, comp: comp)
    }

    static func llegada(_ c: Carta, _ p: Partida, _ j: Int, _ entrada: Entrada, copias: Int, lugar: Carta?, comp: Cosa?) -> Llegada {
        let n = nombre(c), fem = femenino(c), enN = ingles(c), enA = a(enN)
        let nPlural = nombre(c, plural: true), enPlural = plural(enN)
        let generoNota: (String) -> String = { forma in
            "*\(mayus(forma))* is \(fem ? "masculine" : "feminine"), and *\(n)* is \(fem ? "feminine" : "masculine")."
        }
        func enSitio(_ x: Carta) -> String {
            (["mar", "playa", "iglesia", "volcán"].contains(x.lema) ? "at the " : "in the ") + ingles(x)
        }
        func estaUbicacion(plural: Bool) -> Pieza {
            if plural {
                return Pieza("están", ["son", "están"], Prueba(clase: .ser, carta: "estar", por: nPlural, plural: true, notas: [
                    "son": "*Son* says what they are by nature. Where they are right now takes *están*."
                ]))
            }
            return Pieza("está", ["es", "está"], Prueba(clase: .ser, carta: "estar", por: n, notas: [
                "es": "*Es* says what it is by nature. Where it is right now takes *está*."
            ]))
        }
        func otroPieza() -> Pieza {
            let forma = fem ? "otra" : "otro", mal = fem ? "otro" : "otra"
            return Pieza(forma, ["otro", "otra"], Prueba(clase: .concuerda, carta: "otro", por: n, fem: fem, notas: [mal: generoNota(mal)]))
        }
        func nuevoPieza() -> Pieza {
            let forma = fem ? "nueva" : "nuevo", mal = fem ? "nuevo" : "nueva"
            return Pieza(forma, ["nuevo", "nueva"], Prueba(clase: .concuerda, carta: "nuevo", por: n, fem: fem, notas: [mal: generoNota(mal)]))
        }
        func hecho(_ ps: [Pieza], _ en: String) -> Llegada { Llegada(entrada: entrada, piezas: ps, en: en) }

        switch entrada {
        case .viene:
            return hecho([Pieza("viene", ["viene", "vienen"], Prueba(clase: .persona, carta: "venir", por: n, plural: false, en: "come")), un(c), Pieza(n)], "\(mayus(enA)) comes.")
        case .veo:
            return hecho([conjuga(ver, 0, "ver", "see"), un(c), Pieza(n)], "I see \(enA).")
        case .aqui:
            return hecho([Pieza("aquí"), estaUbicacion(plural: false), el(c), Pieza(n)], "Here is the \(enN).")
        case .hay:
            return hecho([Pieza("hay"), un(c), Pieza(n), Pieza("aquí")], "There is \(enA) here.")
        case .tengo:
            return hecho([conjuga(tener, 0, "tener", "have"), un(c), Pieza(n)], "I have \(enA).")
        case .nueva:
            return hecho([Pieza("tengo"), un(c), Pieza(n), nuevoPieza()], "I have a new \(enN).")
        case .llamo:
            return hecho([conjuga(llamar, 0, "llamar", "call"), al(c), Pieza(n)], "I call the \(enN).")
        case .otra:
            return hecho([conjuga(llegar, 2, "llegar", "arrive", n), otroPieza(), Pieza(n)], "Another \(enN) arrives.")
        case .yaTengo:
            let total = min(numeros.count - 1, max(2, copias + 1))
            let enNum = ["", "one", "two", "three", "four", "five", "six", "seven", "eight", "nine", "ten", "eleven", "twelve"][total]
            let sust = Pieza(nPlural, [n, nPlural], Prueba(clase: .número, carta: c.lema, por: n, plural: true, notas: [n: "*\(mayus(n))* is singular, and now you have \(total)."]))
            return hecho([Pieza("ya"), conjuga(tener, 0, "tener", "have"), Pieza(numeros[total]), sust], "Now I have \(enNum) \(enPlural).")
        case .enLugar:
            let l = lugar!
            return hecho([Pieza("hay"), un(c), Pieza(n), Pieza("en"), el(l), Pieza(nombre(l))], "There is \(enA) \(enSitio(l)).")
        case .saleDe:
            let l = lugar!
            return hecho([un(c), Pieza(n), conjuga(salir, 2, "salir", "leave", n), del(l), Pieza(nombre(l))], "\(mayus(enA)) leaves the \(ingles(l)).")
        case .espera:
            let l = lugar!
            return hecho([el(c), Pieza(n), conjuga(esperar, 2, "esperar", "wait", n), Pieza("en"), el(l), Pieza(nombre(l))], "The \(enN) waits \(enSitio(l)).")
        case .conOtra:
            let s = señala(comp!, p, j)
            let compEn = quienesEn([comp!], p, j)
            return hecho([el(c), Pieza(n), conjuga(venir, 2, "venir", "come", n), Pieza("con")] + s, "The \(enN) comes with \(compEn).")
        case .dosJuntas:
            let l = lugar!
            let total = min(numeros.count - 1, max(2, copias + 1))
            let enNum = ["", "one", "two", "three", "four", "five", "six", "seven", "eight", "nine", "ten", "eleven", "twelve"][total]
            let art = Pieza(fem ? "las" : "los", ["los", "las"], Prueba(clase: .artículo, carta: c.lema, por: n, fem: fem))
            let sust = Pieza(nPlural, [n, nPlural], Prueba(clase: .número, carta: c.lema, por: n, plural: true, notas: [n: "*\(mayus(n))* is singular, and there are \(total)."]))
            return hecho([art, Pieza(numeros[total]), sust, estaUbicacion(plural: true), Pieza("en"), el(l), Pieza(nombre(l))], "The \(enNum) \(enPlural) are \(enSitio(l)).")
        }
    }

    private static func mayus(_ s: String) -> String { s.prefix(1).uppercased() + s.dropFirst() }
}
