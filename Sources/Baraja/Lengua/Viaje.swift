import Foundation

/// Going to a place, said differently each time. A match is a journey: each sentence sets out from the last place,
/// alone or with a creature from the table, and what has to be filled in changes with it.
extension Lengua {
    public enum Paso: String, CaseIterable, Sendable {
        case voy, estoy                         // Voy al mar. Ya estoy en el mar.
        case vuelvo, otro, tengo                // the same word again: Vuelvo al mar. Voy a otro pueblo. Ya tengo dos pueblos.
        case vengo, salgo                       // Vengo del pueblo y voy al mar. Salgo de la cueva y voy al mar.
        case va, van, vamos, con                // La loba va al mar. El oso y la loba van… La loba y yo vamos… Voy al mar con la loba.
        case yaNo, paso, para                   // Ya no estoy en el pueblo: estoy en el mar. Paso por el campo y llego al mar. Voy al mar a nadar.
        /// When it starts to turn up, from 1.
        var nivel: Int { switch self { case .voy, .estoy: 1; case .vuelvo, .otro, .tengo, .vengo, .salgo: 2; case .va, .van, .vamos, .con: 3; case .yaNo, .paso, .para: 4 } }
    }
    public struct Viaje: Sendable { public var paso: Paso, piezas: [Pieza], en: String }

    /// What one goes there for.
    static let paraQue: [String: (es: String, en: String)] = [
        "pueblo": ("comprar pan", "buy bread"), "iglesia": ("escuchar las campanas", "listen to the bells"), "mar": ("nadar", "swim"), "playa": ("tomar el sol", "sunbathe"),
        "cárcel": ("ver al ladrón", "see the thief"), "cueva": ("buscar un tesoro", "look for treasure"), "cocina": ("preparar la cena", "make dinner"), "volcán": ("ver la lava", "see the lava"),
        "campo": ("plantar tomates", "plant tomatoes"), "bosque": ("buscar setas", "look for mushrooms"), "baño": ("lavarme las manos", "wash my hands"),
    ]
    /// Places where the other's errand would make sense too.
    private static let parecidos: [Set<String>] = [["mar", "playa"], ["campo", "bosque"], ["cueva", "bosque"], ["iglesia", "pueblo"], ["cocina", "baño"]]

    private static func del(_ c: Carta) -> Pieza {
        let f = femenino(c), n = nombre(c)
        return Pieza(f ? "de la" : "del", ["del", "de la"], Prueba(clase: .contracción, carta: "de", por: n, fem: f, notas: f ? ["del": "*Del* is *de* + *el*, and *\(n)* is feminine."] : ["de la": "*\(n.capitalized)* is masculine, and *de* + *el* runs together: *del*, like French *du*."]))
    }
    private static func estar(_ n: String) -> Pieza { Pieza("estoy", ["soy", "estoy", "está"], Prueba(clase: .ser, carta: "estar", por: "yo", yo: true, notas: ["soy": "*Soy* says who or what you are. Where you are is *estoy*.", "está": "*Está* is “he is” or “she is”. You’re talking about yourself."])) }
    private static func yo(_ f: [String], _ lema: String, _ en: String) -> Pieza { conjuga(f, 0, lema, en) }
    static let ir = ["voy", "vas", "va", "vamos", "vais", "van"], volver = ["vuelvo", "vuelves", "vuelve", "volvemos", "volvéis", "vuelven"], salir = ["salgo", "sales", "sale", "salimos", "salís", "salen"]
    static let pasar = ["paso", "pasas", "pasa", "pasamos", "pasáis", "pasan"], llegar = ["llego", "llegas", "llega", "llegamos", "llegáis", "llegan"]
    /// *Ir* for somebody other than the speaker alone.
    private static func irán(_ k: Int, _ quien: String) -> Pieza {
        let de = [0: "“I go”", 2: "“he goes” or “she goes”", 3: "“we go”", 5: "“they go”"], sujeto = quien.prefix(1).uppercased() + quien.dropFirst()
        let por = [2: "*\(sujeto)* goes alone.", 3: "*\(sujeto)*: with you along, that’s “we”.", 5: "*\(sujeto)*: that’s “they”, and you’re staying."][k]!
        return Pieza(ir[k], [ir[0], ir[2], ir[3], ir[5]], Prueba(clase: .persona, carta: "ir", por: quien, plural: k > 2, en: "go", notas: Dictionary(uniqueKeysWithValues: [0, 2, 3, 5].filter { $0 != k }.map { (ir[$0], "*\(ir[$0].capitalized)* is \(de[$0]!). \(por)") })))
    }

    /// Player `j` going to `c`: one of the ways of saying it up to `nivel`, the newest ones likelier, and never `menos`, which was the last.
    public static func viaje(_ c: Carta, _ p: Partida, _ j: Int, nivel: Int, menos: Paso? = nil, semilla: UInt64) -> Viaje {
        var azar = Azar(s: semilla)
        let de = p.jugadores[j].lugares.last.map { p.cat[$0.carta].carta }, estuvo = p.jugadores[j].lugares.contains { p.cat[$0.carta].carta.lema == c.lema }
        let quienes = p.criaturas(j).filter { p.cat[$0.carta].carta.subtipo != "planta" }
        let pueden = Paso.allCases.filter { x in
            guard x.nivel <= nivel, x != menos else { return false }
            switch x {
            case .voy, .estoy: return true
            case .vuelvo: return estuvo && de?.lema != c.lema
            case .otro: return de?.lema == c.lema
            case .tengo: return estuvo
            case .vengo, .salgo, .yaNo, .paso: return de != nil && de!.lema != c.lema
            case .va, .vamos, .con: return !quienes.isEmpty
            case .van: return quienes.count > 1
            case .para: return paraQue[c.lema] != nil
            }
        }
        let pesos = pueden.map { $0.nivel == nivel ? 3 : $0.nivel == nivel - 1 ? 2 : 1 }
        var k = Int.random(in: 0..<max(1, pesos.reduce(0, +)), using: &azar), paso = pueden.first ?? .voy
        for (x, w) in zip(pueden, pesos) { if k < w { paso = x; break }; k -= w }
        return viaje(c, p, j, paso, de: de, con: Array(quienes.shuffled(using: &azar).prefix(paso == .van ? 2 : 1)), &azar)
    }
    static func viaje(_ c: Carta, _ p: Partida, _ j: Int, _ paso: Paso, de: Carta?, con quienes: [Cosa], _ azar: inout Azar) -> Viaje {
        let n = Pieza(nombre(c)), sitio = "the " + ingles(c), otro = de.map { "the " + ingles($0) } ?? ""
        let s = lista(grupos(quienes, p, j)), quien = une(s, suelta: true), who = quienes.isEmpty ? "" : quienesEn(quienes, p, j)
        // One can count fields, not countrysides.
        let one = c.lema == "campo" ? "field" : ingles(c)
        /// In the kitchen, at the beach.
        func en(_ x: Carta) -> String { (["mar", "playa", "iglesia", "volcán"].contains(x.lema) ? "at the " : "in the ") + ingles(x) }
        func hecho(_ q: [Pieza], _ inglés: String) -> Viaje { Viaje(paso: paso, piezas: q, en: inglés) }
        switch paso {
        case .voy: return hecho([Pieza("voy"), al(c), n], "I’m going to \(sitio).")
        case .estoy: return hecho([Pieza("ya"), estar(nombre(c)), Pieza("en"), el(c), n], "Now I’m \(en(c)).")
        case .vuelvo: return hecho([yo(volver, "volver", "go back"), al(c), n], "I’m going back to \(sitio).")
        case .otro: return hecho([Pieza("voy"), Pieza("a"), Pieza(femenino(c) ? "otra" : "otro", ["otro", "otra"], Prueba(clase: .concuerda, carta: "otro", por: nombre(c), fem: femenino(c))), n], "I’m going to another \(one).")
        case .tengo:
            let k = min(numeros.count - 1, p.jugadores[j].lugares.filter { p.cat[$0.carta].carta.lema == c.lema }.count + 1), uno = nombre(c), varios = nombre(c, plural: true)
            return hecho([Pieza("ya"), conjuga(tener, 0, "tener", "have"), Pieza(numeros[k]), Pieza(varios, [uno, varios], Prueba(clase: .número, carta: c.lema, por: uno, plural: true, notas: [uno: "*\(mayúscula(uno))* is only one, and you have \(k)."]))], "Now I have \(["", "one", "two", "three", "four", "five", "six", "seven", "eight", "nine", "ten", "eleven", "twelve"][k]) \(plural(one)).")
        case .vengo: return hecho([yo(venir, "venir", "come"), del(de!), Pieza(nombre(de!)), Pieza("y"), Pieza("voy"), al(c), n], "I’m coming from \(otro) and going to \(sitio).")
        case .salgo: return hecho([yo(salir, "salir", "leave"), del(de!), Pieza(nombre(de!)), Pieza("y"), Pieza("voy"), al(c), n], "I leave \(otro) and go to \(sitio).")
        case .va: return hecho(s + [irán(2, quien), al(c), n], "\(mayúscula(who)) goes to \(sitio).")
        case .van: return hecho(s + [irán(5, quien), al(c), n], "\(mayúscula(who)) go to \(sitio).")
        case .vamos: return hecho(s + [Pieza("y"), Pieza("yo"), irán(3, quien + " y yo"), al(c), n], "\(mayúscula(who)) and I go to \(sitio).")
        case .con: return hecho([Pieza("voy"), al(c), n, Pieza("con")] + s, "I’m going to \(sitio) with \(who).")
        case .yaNo: return hecho([Pieza("ya"), Pieza("no"), Pieza("estoy"), Pieza("en"), el(de!), Pieza(nombre(de!) + ":"), estar(nombre(c)), Pieza("en"), el(c), n], "I’m not \(en(de!)) anymore: I’m \(en(c)).")
        case .paso: return hecho([yo(pasar, "pasar", "pass"), Pieza("por"), el(de!), Pieza(nombre(de!)), Pieza("y"), yo(llegar, "llegar", "arrive"), al(c), n], "I pass through \(otro) and arrive at \(sitio).")
        case .para:
            let a = paraQue[c.lema]!, malas = paraQue.keys.filter { x in x != c.lema && !parecidos.contains { $0.isSuperset(of: [x, c.lema]) } }.sorted().shuffled(using: &azar).prefix(2).map { paraQue[$0]! }
            let notas = Dictionary(uniqueKeysWithValues: malas.map { ($0.es, "*\(mayúscula($0.es))* is “to \($0.en)”. \(mayúscula(en(c)))?") })
            return hecho([Pieza("voy"), al(c), n, Pieza("a"), Pieza(a.es, ([a] + malas).map(\.es).shuffled(using: &azar), Prueba(clase: .sentido, carta: c.lema, por: nombre(c), notas: notas))], "I’m going to \(sitio) to \(a.en).")
        }
    }
    private static func mayúscula(_ s: String) -> String { s.prefix(1).uppercased() + s.dropFirst() }
}
