import Foundation

enum Topic: String, CaseIterable, Codable, Identifiable {
    case multiply, divide, add, subtract, powers, roots, fractions, decimals, percent, ratios, equations, order, mental
    var id: String { rawValue }
    var name: String {
        switch self {
        case .multiply: return "الضرب"
        case .divide: return "القسمة"
        case .add: return "الجمع"
        case .subtract: return "الطرح"
        case .powers: return "الأسس"
        case .roots: return "الجذور"
        case .fractions: return "الكسور"
        case .decimals: return "الأعداد العشرية"
        case .percent: return "النسب المئوية"
        case .ratios: return "النسب والتناسب"
        case .equations: return "المعادلات"
        case .order: return "ترتيب العمليات"
        case .mental: return "الحساب الذهني"
        }
    }
    var symbol: String {
        switch self {
        case .multiply: return "×"; case .divide: return "÷"; case .add: return "+"; case .subtract: return "−"
        case .powers: return "x²"; case .roots: return "√"; case .fractions: return "½"; case .decimals: return "0.5"
        case .percent: return "%"; case .ratios: return ":"; case .equations: return "x"; case .order: return "( )"; case .mental: return "⚡"
        }
    }
    var tableBased: Bool { [.multiply,.divide,.add,.subtract].contains(self) }
    var tip: String {
        switch self {
        case .multiply: return "الضرب هو الجمع المتكرر. تذكّر أن تبديل العددين لا يغيّر الناتج."
        case .divide: return "القسمة عكس الضرب: ابحث عن العدد الذي نضربه بالمقسوم عليه لنحصل على المقسوم."
        case .add: return "أضف العشرات ثم الآحاد، أو أكمل إلى أقرب عشرة."
        case .subtract: return "اطرح العدد على مراحل، وتحقق من النتيجة بالجمع."
        case .powers: return "الأس 2 يعني ضرب العدد في نفسه."
        case .roots: return "الجذر التربيعي هو العدد الذي إذا ضربته في نفسه حصلت على العدد الأصلي."
        case .fractions: return "وحّد المقامات قبل الجمع، ثم اجمع البسطين."
        case .decimals: return "رتّب الفاصلة العشرية تحت الفاصلة عند الجمع والطرح."
        case .percent: return "اقسم النسبة على 100 ثم اضربها في العدد."
        case .ratios: return "في التناسب، اضرب طرفي النسبة في العدد نفسه. استخدم الضرب التبادلي لعزل المجهول."
        case .equations: return "اعكس العملية لعزل المجهول x."
        case .order: return "الأقواس أولًا، ثم الأسس، ثم الضرب والقسمة، وأخيرًا الجمع والطرح."
        case .mental: return "قسّم الأعداد الكبيرة إلى أجزاء يسهل جمعها وطرحها."
        }
    }
}

struct Question: Codable, Hashable, Identifiable {
    let topic: Topic
    let prompt: String
    let answer: Double
    let explanation: String
    var id: String { topic.rawValue + "|" + prompt }
    var displayAnswer: String { Self.format(answer) }
    static func format(_ v: Double) -> String {
        guard v.isFinite else { return "خطأ" }
        if v == 0 { return "0" }
        if v.rounded() == v, abs(v) < 1e15 { return String(format: "%.0f", locale: Locale(identifier: "en_US_POSIX"), v) }
        if abs(v) < 0.000001 || abs(v) >= 1e15 { return String(format: "%.10g", locale: Locale(identifier: "en_US_POSIX"), v) }
        var out = String(format: "%.6f", locale: Locale(identifier: "en_US_POSIX"), v)
        while out.last == "0" { out.removeLast() }
        if out.last == "." { out.removeLast() }
        return out == "-0" ? "0" : out
    }
    static func normalize(_ text: String) -> String {
        let arabic = Array("٠١٢٣٤٥٦٧٨٩۰۱۲۳۴۵۶۷۸۹")
        return text.reduce(into:"") { result,ch in
            if let index=arabic.firstIndex(of:ch) { result += String(index % 10) }
            else if ch == "٫" || ch == "," { result += "." }
            else if ch == "−" || ch == "–" { result += "-" }
            else if ch == "٬" || ch == "\u{200E}" || ch == "\u{200F}" || ch == "\u{061C}" { }
            else { result.append(ch) }
        }
    }
    static func parse(_ text: String) -> Double? {
        guard text.count <= 128 else { return nil }
        let normalized=normalize(text).trimmingCharacters(in:.whitespacesAndNewlines)
        let parts=normalized.split(separator:"/",omittingEmptySubsequences:false)
        if parts.count==2,
           let a=Double(String(parts[0]).trimmingCharacters(in:.whitespaces)),
           let b=Double(String(parts[1]).trimmingCharacters(in:.whitespaces)),
           a.isFinite,b.isFinite,b != 0 {
            let value=a/b; return value.isFinite ? value:nil
        }
        guard let value=Double(normalized),value.isFinite else{return nil}
        return value
    }
    func accepts(_ text: String) -> Bool {
        guard let v = Self.parse(text), v.isFinite else { return false }
        return answer.isFinite && abs(v - answer) <= max(0.000001,abs(answer)*1e-12)
    }
    var options: [String] {
        var values: Set<Double> = [answer]
        let step = answer.rounded() == answer ? 1.0 : 0.25
        for offset in [-2.0, 1, 3, 5, -4] where values.count < 4 { values.insert(answer + offset * step) }
        return values.map(Self.format).shuffled()
    }
}

enum Practice {
    static func make(_ t: Topic, _ rawA: Int, _ rawB: Int, reverse: Bool = false) -> Question {
        let a=min(9999,max(1,rawA)), b=min(9999,max(1,rawB))
        let q: String; let ans: Double; let e: String
        switch t {
        case .multiply:
            if reverse { q = "\(a) × ? = \(a*b)"; ans = Double(b); e = "\(a*b) ÷ \(a) = \(b)" }
            else { q = "\(a) × \(b)"; ans = Double(a*b); e = "\(a) مكررًا \(b) مرات = \(a*b)" }
        case .divide: q = "\(a*b) ÷ \(a)"; ans = Double(b); e = "\(a) × \(b) = \(a*b)"
        case .add: q = "\(a) + \(b)"; ans = Double(a+b); e = "نجمع \(a) و\(b) لنحصل على \(a+b)"
        case .subtract: q = "\(a+b) − \(a)"; ans = Double(b); e = "\(a) + \(b) = \(a+b)"
        case .powers: q = "\(a)²"; ans = Double(a*a); e = "\(a) × \(a) = \(a*a)"
        case .roots: q = "√\(a*a)"; ans = Double(a); e = "\(a) × \(a) = \(a*a)"
        case .fractions:
            let x = (a % 7) + 1, y = (b % 7) + 1
            q = "\(x)/8 + \(y)/8"; ans = Double(x+y)/8; e = "المقام موحّد: (\(x)+\(y))/8 = \(x+y)/8"
        case .decimals:
            q = "\(Question.format(Double(a)/10)) + \(Question.format(Double(b)/10))"
            ans = Double(a+b)/10; e = "نجمع الأعشار: \(a+b)/10"
        case .percent:
            let p = (a % 10 + 1)*10, n = b*10
            q = "\(p)% × \(n)"; ans = Double(p*n)/100; e = "\(p) ÷ 100 × \(n)"
        case .ratios:
            q = "\(a) : \(b) = \(a*2) : x"; ans = Double(b*2); e = "نضاعف طرفي النسبة: \(b) × 2 = \(b*2)"
        case .equations: q = "x + \(a) = \(a+b)"; ans = Double(b); e = "x = \(a+b) − \(a) = \(b)"
        case .order: q = "\(a) + \(b) × 2"; ans = Double(a+b*2); e = "الضرب أولًا: \(b) × 2 = \(b*2)، ثم نضيف \(a)"
        case .mental: q = "\(a*10+3) + \(b*10+7)"; ans = Double((a+b+1)*10); e = "نجمع العشرات ثم 3 + 7 = 10"
        }
        return Question(topic:t,prompt:q,answer:ans,explanation:e)
    }
    static func lesson(_ t: Topic, table: Int) -> [Question] {
        (1...12).map { make(t, t.tableBased ? table : $0, t.tableBased ? $0 : (($0 + 3) % 12 + 1)) }
    }
    static func quiz(topic: Topic?, table: Int?, difficulty: Int, count: Int, reverse: Bool = false) -> [Question] {
        let maxN = [6,12,24,50][min(max(difficulty,0),3)]
        let count = min(100,max(0,count))
        guard count > 0 else { return [] }
        if let t = topic, let a = table, t.tableBased {
            let bank = (1...12).map { make(t,min(12,max(1,a)),$0,reverse: reverse && t == .multiply) }
            return (0..<max(1,count)).map { _ in () }.enumerated().reduce(into: [Question]()) { out, item in
                if item.offset % bank.count == 0 { out.append(contentsOf: bank.shuffled()) }
            }.prefix(count).map { $0 }
        }
        var result: [Question] = []
        for _ in 0..<max(1,count) {
            let t = topic ?? Topic.allCases.randomElement()!
            result.append(make(t,Int.random(in:1...maxN),Int.random(in:1...maxN),reverse:reverse && t == .multiply))
        }
        return result
    }
}

struct Attempt: Codable, Identifiable {
    var id = UUID()
    let date: Date
    let question: Question
    let input: String
    let correct: Bool
    let seconds: Double
}
struct Mistake: Codable, Identifiable {
    let question: Question
    var id: String { question.id }
    var failures: Int = 0
    var successes: Int = 0
    var lastAnswer: String = ""
    var due = Date()
    var mastered: Bool { successes >= 3 }
}
struct Session: Codable, Identifiable {
    var id = UUID()
    let date: Date
    let label: String
    let correct: Int
    let total: Int
    let seconds: Double
    var score: Int { total <= 0 ? 0 : Int((Double(min(total,max(0,correct)))/Double(total)*100).rounded()) }
}
struct Record: Codable {
    var attempts: [Attempt] = []
    var mistakes: [Mistake] = []
    var sessions: [Session] = []
    var favorites: [Question] = []
    var openedLesson: String = ""
    // Backward-compatible record schema; reject malformed or unsafe imported values.
    var isValid: Bool {
        func valid(_ q:Question)->Bool {
            q.answer.isFinite && abs(q.answer)<1e15 && q.prompt.count<=160 && q.explanation.count<=1000
        }
        return attempts.count<=100_000 && mistakes.count<=100_000 && sessions.count<=100_000 && favorites.count<=100_000
            && attempts.allSatisfy { valid($0.question) && $0.seconds.isFinite && $0.seconds>=0 && $0.input.count<=1000 }
            && mistakes.allSatisfy { valid($0.question) && $0.failures>=0 && $0.failures<=1_000_000 && $0.successes>=0 && $0.successes<=1_000_000 && $0.lastAnswer.count<=1000 }
            && sessions.allSatisfy { $0.total>=0 && $0.correct>=0 && $0.correct<=$0.total && $0.seconds.isFinite && $0.seconds>=0 }
            && favorites.allSatisfy(valid)
    }
}


// Bounded recursive descent parser. Powers are right-associative and bind
// before unary signs; square roots and postfix percentage are supported.
struct ArithmeticParser {
    private var chars:[Character]
    private var index=0
    private var depth=0
    init(_ input:String) {
        let normalized=Question.normalize(input)
        chars=normalized.count>256 ? [] : Array(normalized.compactMap { ch -> Character? in
            switch ch {case "×","x","X":return "*";case "÷":return "/";default:return ch.isWhitespace ? nil:ch}
        })
    }
    mutating func run()->Double? {
        guard let value=expression(),index==chars.count,value.isFinite else{return nil}
        return value
    }
    private mutating func expression()->Double? {
        guard var value=term() else{return nil}
        while index<chars.count,(chars[index]=="+" || chars[index]=="-") {
            let op=chars[index];index+=1
            guard let other=term() else{return nil};value=op=="+" ? value+other:value-other
        }
        return value
    }
    private mutating func term()->Double? {
        guard var value=unary() else{return nil}
        while index<chars.count,(chars[index]=="*" || chars[index]=="/") {
            let op=chars[index];index+=1
            guard let other=unary(),op != "/" || other != 0 else{return nil}
            value=op=="*" ? value*other:value/other
        }
        return value
    }
    private mutating func unary()->Double? {
        guard depth<32,index<chars.count else{return nil}
        depth+=1;defer{depth-=1}
        if chars[index]=="-" || chars[index]=="+" {
            let sign=chars[index];index+=1;guard let n=unary() else{return nil};return sign=="-" ? -n:n
        }
        if chars[index]=="√" {
            index+=1;guard let n=unary(),n>=0 else{return nil};return sqrt(n)
        }
        guard var value=primary() else{return nil}
        while index<chars.count,chars[index]=="%" { index+=1;value/=100 }
        if index<chars.count,chars[index]=="^" {index+=1;guard let rhs=unary() else{return nil};value=pow(value,rhs)}
        return value.isFinite ? value:nil
    }
    private mutating func primary()->Double? {
        guard index<chars.count else{return nil}
        if chars[index]=="(" {
            index+=1;guard let n=expression(),index<chars.count,chars[index]==")" else{return nil};index+=1;return n
        }
        let start=index
        while index<chars.count,("0123456789.".contains(chars[index])) { index+=1 }
        guard index>start else{return nil}
        return Double(String(chars[start..<index]))
    }
}

// Turn mathematical notation into words before passing it to Arabic TTS.
// This is deterministic and local; avoid reading symbols aloud as punctuation.
enum MathSpokenText {
    static func make(_ input:String)->String {
        var value=Question.normalize(input)
        let replacements=[("×"," ضرب "),("÷"," قسمة "),("−"," ناقص "),("-"," ناقص "),("+"," زائد "),("="," يساوي "),("²"," تربيع "),("√"," الجذر التربيعي للعدد "),("%"," بالمئة "),("/"," على "),("^"," أُس "),("?"," المجهول "),("؟","؟"),("x"," سين "),(":", " إلى ")]
        for (a,b) in replacements { value=value.replacingOccurrences(of:a,with:b) }
        let formatter=NumberFormatter()
        formatter.locale=Locale(identifier:"ar_SA")
        formatter.numberStyle = .spellOut
        guard let re=try? NSRegularExpression(pattern:"[0-9]+(?:\\.[0-9]+)?") else{return value}
        let range=NSRange(value.startIndex..<value.endIndex,in:value)
        for match in re.matches(in:value,range:range).reversed(){
            if let r=Range(match.range,in:value),let number=Double(value[r]),number.isFinite,abs(number)<1e12,
               let spoken=formatter.string(from:NSNumber(value:number)){
                value.replaceSubrange(r,with:spoken)
            }
        }
        return value.replacingOccurrences(of:"  +",with:" ",options:.regularExpression)
    }
}
