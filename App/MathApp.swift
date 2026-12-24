import SwiftUI
import UIKit
import PencilKit
import Vision
import ImageIO
import AVFoundation
import UserNotifications
import UniformTypeIdentifiers

private let purple = StudyTheme.indigo
private let aqua = StudyTheme.mint
private let orange = StudyTheme.gold
extension Topic {
    var tint: Color {
        switch self {
        case .multiply,.powers,.equations: return purple
        case .divide,.roots,.decimals: return StudyTheme.sky
        case .add,.fractions,.percent,.ratios: return aqua
        case .mental,.order: return StudyTheme.berry
        default: return Color(red:0.76,green:0.37,blue:0.10)
        }
    }
}
extension View {
    func panel() -> some View {
        self.padding(16).frame(maxWidth: .infinity, alignment: .leading)
            .background(StudyTheme.card, in: RoundedRectangle(cornerRadius: 22))
            .overlay(RoundedRectangle(cornerRadius:22).strokeBorder(purple.opacity(0.08)))
            .shadow(color:purple.opacity(0.06),radius:8,x:0,y:3)
    }
    func primaryButton() -> some View {
        self.font(.headline).frame(maxWidth: .infinity).padding(.vertical, 14)
            .foregroundStyle(.white).background(StudyTheme.hero, in: RoundedRectangle(cornerRadius: 17))
            .shadow(color:purple.opacity(0.16),radius:5,x:0,y:3)
    }
}

@MainActor final class StudyStore: ObservableObject {
    @Published var record: Record = .init()
    @Published var examActive = false
    @Published var error: String?
    private let key = "MAZENMath.record.v1"
    init() {
        if let data = UserDefaults.standard.data(forKey: key) {
            do { let decoded=try JSONDecoder().decode(Record.self,from:data)
                guard decoded.isValid else{throw CocoaError(.fileReadCorruptFile)}
                record=decoded }
            catch { UserDefaults.standard.set(data,forKey:key+".recovery");self.error = "تعذرت قراءة التقدم؛ احتُفظ بالبيانات الأصلية في نسخة استرداد محلية." }
        }
    }
    func persist() {
        do { UserDefaults.standard.set(try JSONEncoder().encode(record), forKey:key) }
        catch { self.error = "تعذر حفظ التقدم." }
    }
    func add(_ attempt: Attempt) {
        record.attempts.append(attempt)
        if let i = record.mistakes.firstIndex(where: {$0.id == attempt.question.id}) {
            if attempt.correct {
                record.mistakes[i].successes = min(1_000_000,max(0,record.mistakes[i].successes)+1)
                let days = [1.0,3,7][min(max(0,record.mistakes[i].successes-1),2)]
                record.mistakes[i].due = Calendar.current.date(byAdding:.day,value:Int(days),to:attempt.date) ?? attempt.date
            } else {
                record.mistakes[i].failures = min(1_000_000,max(0,record.mistakes[i].failures)+1)
                record.mistakes[i].successes = 0
                record.mistakes[i].lastAnswer = attempt.input
                record.mistakes[i].due = attempt.date
            }
        } else if !attempt.correct {
            record.mistakes.append(Mistake(question:attempt.question, failures:1, lastAnswer:attempt.input, due:attempt.date))
        }
        persist()
    }
    func finish(_ session: Session) { record.sessions.append(session); persist() }
    func lesson(_ id:String) { record.openedLesson = id; persist() }
    func favorite(_ question: Question) {
        if let i = record.favorites.firstIndex(where:{$0.id == question.id}) { record.favorites.remove(at:i) }
        else { record.favorites.append(question) }
        persist()
    }
    var pending: [Mistake] { record.mistakes.filter{!$0.mastered} }
    var due: [Mistake] { record.mistakes.filter{$0.due <= Date()} }
    func accuracy(_ topic: Topic? = nil) -> Int {
        let attempts = record.attempts.filter { topic == nil || $0.question.topic == topic }
        return attempts.isEmpty ? 0 : Int((100*Double(attempts.filter(\.correct).count)/Double(attempts.count)).rounded())
    }
    func difficulty(_ topic: Topic? = nil) -> Int {
        let recent = Array(record.attempts.filter { topic == nil || $0.question.topic == topic }.suffix(20))
        guard recent.count >= 8 else { return 0 }
        let rate = Double(recent.filter(\.correct).count)/Double(recent.count)
        let avg = recent.map(\.seconds).reduce(0,+)/Double(recent.count)
        if rate >= 0.95 && avg < 5 { return 3 }; if rate >= 0.85 && avg < 10 { return 2 }; if rate >= 0.65 { return 1 }; return 0
    }
    var xp: Int { record.attempts.filter(\.correct).count * 10 }
    var level: Int { xp/100 + 1 }
    var today: Int { record.attempts.filter{Calendar.current.isDateInToday($0.date)}.count }
    var streak: Int {
        let cal = Calendar.current
        let dates = Set(record.attempts.map{cal.startOfDay(for:$0.date)})
        var day = cal.startOfDay(for:Date()), count = 0
        if !dates.contains(day) { day = cal.date(byAdding:.day,value:-1,to:day) ?? day }
        while dates.contains(day) { count += 1; day = cal.date(byAdding:.day,value:-1,to:day) ?? day }
        return count
    }
    func smartQuiz(count:Int=12) -> [Question] {
        let review = Array(due.sorted{$0.failures>$1.failures}.prefix(count/2)).map(\.question)
        let weak = Topic.allCases
            .sorted { accuracy($0) < accuracy($1) }
        let choices = Array(weak.prefix(4))
        var questions = review
        while questions.count < count {
            let t = choices.randomElement() ?? Topic.allCases.randomElement()!
            questions += Practice.quiz(topic:t,table:nil,difficulty:difficulty(t),count:1,reverse:Bool.random())
        }
        return questions.shuffled()
    }
}

@main struct MathApp: App {
    @StateObject private var store = StudyStore()
    @AppStorage("appearance") private var appearance = "light"
    @AppStorage("largeText") private var largeText = false
    var body: some Scene {
        WindowGroup {
            RootView().environmentObject(store)
                .environment(\.layoutDirection,.rightToLeft)
                .environment(\.locale,Locale(identifier:"ar"))
                .preferredColorScheme(appearance == "dark" ? .dark : appearance == "auto" ? nil : .light)
                .dynamicTypeSize(largeText ? .xLarge : .large)
                .tint(purple)
        }
    }
}

struct RootView: View {
    @EnvironmentObject var store: StudyStore
    @State private var tab = 0
    @State private var calculator = false
    @State private var drawSize = 0
    @State private var askDrawing = false
    @State private var drawing = PKDrawing()
    var body: some View {
        VStack(spacing:0) {
            HStack(spacing:12) {
                VStack(alignment:.leading,spacing:2) {
                    Text("MAZEN Math").font(.headline.bold()).foregroundStyle(purple)
                    Text("رحلتك لإتقان الرياضيات").font(.caption).foregroundStyle(.secondary)
                }
                Spacer()
                Button { calculator = false; askDrawing = true } label: {
                    Image(systemName:"pencil.tip.crop.circle").font(.title2).frame(width:44,height:44)
                }.accessibilityLabel("الرسام").accessibilityIdentifier("root.drawing")
                Button { drawSize = 0; calculator.toggle() } label: {
                    Image(systemName:"calculator").font(.title2).frame(width:44,height:44)
                }.accessibilityLabel("الحاسبة").accessibilityIdentifier("root.calculator").disabled(store.examActive)
            }.padding(.horizontal,16).padding(.vertical,5).background(StudyTheme.card)
            Divider()
            TabView(selection:$tab) {
                NavigationStack { HomeView(tab:$tab) }.tabItem { Label("الرئيسية",systemImage:"house") }.tag(0)
                NavigationStack { LearnView() }.tabItem { Label("التعلم",systemImage:"book") }.tag(1)
                NavigationStack { CoachView() }.tabItem { Label("المدرب",systemImage:"brain.head.profile") }.tag(2)
                NavigationStack { StatsView() }.tabItem { Label("إنجازاتي",systemImage:"trophy") }.tag(3)
                NavigationStack { SettingsView() }.tabItem { Label("الإعدادات",systemImage:"gearshape") }.tag(4)
            }
        }
        .background(StudyTheme.canvas)
        .confirmationDialog("مساحة الرسام",isPresented:$askDrawing,titleVisibility:.visible) {
            Button("نصف الشاشة") { drawSize = 1 }
            Button("ملء الشاشة") { drawSize = 2 }
            Button("إلغاء",role:.cancel) {}
        }
        .safeAreaInset(edge:.bottom,spacing:0) {
            if drawSize == 1 {
                GeometryReader{g in
                    DrawingPanel(drawing:$drawing,onClose:{drawSize=0}).frame(width:g.size.width,height:g.size.height)
                }.frame(height:min(270,UIScreen.main.bounds.height*0.42))
                    .background(.regularMaterial)
            }
        }
        .fullScreenCover(isPresented:Binding(get:{drawSize==2},set:{if !$0 {drawSize=0}})) {
            DrawingPanel(drawing:$drawing,onClose:{drawSize=0}).padding()
        }
        .overlay(alignment:.top) {
            if calculator && !store.examActive {
                GeometryReader { geometry in
                    HStack { Spacer(minLength:0).allowsHitTesting(false); CalculatorView(onClose:{calculator=false})
                            .frame(width:min(270,max(180,geometry.size.width*0.58)))
                            .frame(height:min(342,max(100,geometry.size.height-18)),alignment:.top)
                    }.environment(\.layoutDirection,.leftToRight).padding(.horizontal,8).padding(.top,8)
                }
            }
        }
        .onChange(of:store.examActive) { active in if active { calculator=false } }
        .alert("تنبيه",isPresented:Binding(get:{store.error != nil},set:{if !$0 {store.error=nil}})) {
            Button("حسنًا"){store.error=nil}
        } message:{Text(store.error ?? "")}
    }
}

struct HomeView: View {
    @EnvironmentObject var store:StudyStore
    @AppStorage("dailyGoal") var dailyGoal = 20
    @Binding var tab:Int
    var body: some View {
        ScrollView {
            VStack(alignment:.leading,spacing:18) {
                VStack(alignment:.leading,spacing:12) {
                    HStack {
                        VStack(alignment:.leading,spacing:4) {
                            Text("مرحبًا يا بطل!").font(.title.bold())
                            Text("أنا الأستاذ مازن. خطوة صغيرة اليوم، إنجاز كبير غدًا.").font(.subheadline).fixedSize(horizontal:false,vertical:true)
                        }
                        Spacer()
                        ProfessorMascot().frame(width:100,height:100)
                    }
                    Text("المستوى \(store.level)  •  \(store.xp) XP").font(.headline)
                    ProgressView(value:Double(store.xp%100),total:100).tint(.white)
                }.padding(20).foregroundStyle(.white).background(
                    StudyTheme.hero,
                    in:RoundedRectangle(cornerRadius:24))
                HStack(spacing:12) {
                    stat("هدف اليوم","\(store.today)/\(dailyGoal)","target",aqua)
                    stat("السلسلة","\(store.streak) يوم","flame.fill",orange)
                }
                NavigationLink {NotebookLaunch(topic:.multiply)} label:{
                    HStack(spacing:12){
                        Image(systemName:"book.pages.fill").font(.title2).foregroundStyle(purple).frame(width:50,height:50).background(purple.opacity(0.12),in:RoundedRectangle(cornerRadius:16))
                        VStack(alignment:.leading,spacing:4){Text("افتح الدفتر الذكي").font(.headline);Text("اكتب مسألتك واتبع القلم خطوة بخطوة").font(.caption).foregroundStyle(.secondary)}
                        Spacer();Image(systemName:"chevron.left").foregroundStyle(purple)
                    }.panel()
                }.buttonStyle(.plain).accessibilityIdentifier("home.notebook")
                VStack(alignment:.leading,spacing:12) {
                    Text("ابدأ التعلم").font(.title3.bold())
                    LazyVGrid(columns:[GridItem(.adaptive(minimum:130),spacing:12)],spacing:12) {
                        ForEach(Array(Topic.allCases.prefix(4))) { t in
                            NavigationLink { TopicView(topic:t) } label:{ TopicCard(topic:t) }.buttonStyle(.plain)
                        }
                    }
                    Button {tab=1} label:{Label("كل المهارات",systemImage:"arrow.left").primaryButton()}
                }
                NavigationLink {
                    QuizView(title:"تحدي اليوم",questions:store.smartQuiz(count:10),mode:.choices,timeLimit:0)
                } label: {
                    HStack {
                        Image(systemName:"flame.fill").font(.title).foregroundStyle(orange)
                        VStack(alignment:.leading){Text("التحدي اليومي").font(.headline);Text("10 مسائل مختارة لمستواك").font(.caption).foregroundStyle(.secondary)}
                        Spacer();Image(systemName:"chevron.left").foregroundStyle(purple)
                    }.panel()
                }.buttonStyle(.plain)
                Button {tab=2} label:{
                    Label("راجع أخطاءك (\(store.pending.count))",systemImage:"checkmark.circle.trianglebadge.exclamationmark").panel()
                }.buttonStyle(.plain)
            }.padding(18)
        }.navigationTitle("الرئيسية").navigationBarTitleDisplayMode(.inline)
        .background(StudyTheme.canvas)
    }
    func stat(_ title:String,_ value:String,_ icon:String,_ color:Color) -> some View {
        VStack(alignment:.leading,spacing:8) {
            Image(systemName:icon).foregroundStyle(color).font(.title2)
            Text(value).font(.headline);Text(title).font(.caption).foregroundStyle(.secondary)
        }.panel()
    }
}

struct TopicCard: View {
    let topic:Topic
    var body:some View {
        VStack(alignment:.leading,spacing:8) {
            Text(topic.symbol).font(.system(size:35,weight:.bold,design:.rounded))
            Text(topic.name).font(.headline).lineLimit(2)
        }.foregroundStyle(.white).padding(16).frame(minHeight:115).frame(maxWidth:.infinity,alignment:.leading)
            .background(topic.tint.gradient,in:RoundedRectangle(cornerRadius:20))
    }
}

struct LearnView:View {
    @EnvironmentObject var store: StudyStore
    var body:some View {
        ScrollView {
            VStack(alignment:.leading,spacing:18) {
                Text("المهارات الأساسية").font(.title2.bold())
                LazyVGrid(columns:[GridItem(.adaptive(minimum:135),spacing:12)],spacing:12) {
                    ForEach(Topic.allCases){t in
                        NavigationLink {TopicView(topic:t)} label:{TopicCard(topic:t)}.buttonStyle(.plain)
                    }
                }
                Text("تمارين مختلطة").font(.title3.bold())
                NavigationLink {QuizSetup(topic:nil,table:nil)} label:{Label("اختبار شامل",systemImage:"shuffle").primaryButton()}
            }.padding(18)
        }.navigationTitle("التعلم").background(StudyTheme.canvas)
    }
}
struct TopicView:View {
    let topic:Topic
    @EnvironmentObject var store:StudyStore
    var body:some View {
        ScrollView {
            VStack(alignment:.leading,spacing:16) {
                VStack(alignment:.leading,spacing:8){
                    Text(topic.symbol).font(.largeTitle.bold()).foregroundStyle(topic.tint)
                    Text(topic.tip).font(.body)
                    ProgressView(value:Double(store.accuracy(topic)),total:100).tint(topic.tint)
                    Text("دقة الإجابات: \(store.accuracy(topic))%").font(.caption).foregroundStyle(.secondary)
                }.panel()
                if topic.tableBased {
                    LazyVGrid(columns:[GridItem(.adaptive(minimum:92),spacing:12)],spacing:12) {
                        ForEach(1...12,id:\.self){n in
                            NavigationLink {LessonView(topic:topic,table:n)} label:{
                                VStack {
                                    Text("\(n)").font(.largeTitle.bold()).foregroundStyle(topic.tint)
                                    Text("جدول \(n)").font(.caption)
                                }.panel()
                            }.buttonStyle(.plain)
                        }
                    }
                } else {
                    NavigationLink {LessonView(topic:topic,table:1)} label:{Label("أمثلة وشرح",systemImage:"book").primaryButton()}
                }
                NavigationLink {NotebookLaunch(topic:topic)} label:{Label("طرق الحل • الدفتر الذكي",systemImage:"book.pages").primaryButton()}
                NavigationLink {QuizSetup(topic:topic,table:nil)} label:{Label("اختبار شامل لهذا القسم",systemImage:"checkmark.seal").primaryButton()}
            }.padding(18)
        }.navigationTitle(topic.name).background(StudyTheme.canvas)
    }
}
struct LessonView:View {
    let topic:Topic
    let table:Int
    @EnvironmentObject var store:StudyStore
    @AppStorage("focusMode") var focus = false
    @State private var revealAll = true
    @StateObject private var speech=TutorSpeech()
    @AppStorage("tutorVoice") private var voice=""
    @AppStorage("tutorRate") private var voiceRate=1.0
    @State private var group = 0
    @State private var gradual = false
    var body:some View {
        let questions = Practice.lesson(topic,table:table)
        let shown = gradual ? Array(questions.dropFirst(group*3).prefix(3)) : questions
        ScrollView {
            VStack(spacing:14) {
                if !focus {Text(topic.tip).panel()}
                Toggle("إظهار الإجابات",isOn:$revealAll).panel()
                Toggle("حفظ تدريجي (3 مسائل)",isOn:$gradual).panel()
                ForEach(shown,id:\.id){q in
                    ViewThatFits(in:.horizontal){
                    HStack {
                        VStack(alignment:.leading,spacing:5){
                            Text(q.prompt + (revealAll ? " = "+q.displayAnswer : " = ؟"))
                                .font(.system(.title2,design:.rounded).bold()).environment(\.layoutDirection,.leftToRight)
                            if revealAll && !focus{Text(q.explanation).font(.caption).foregroundStyle(.secondary)}
                        }
                        Spacer()
                        NotebookButton(question:q,title:"اشرح",compact:true)
                        Button{ store.favorite(q) } label:{Image(systemName:store.record.favorites.contains(where:{$0.id==q.id}) ? "star.fill":"star").foregroundStyle(orange)}.buttonStyle(.plain)
                    }
                    VStack(alignment:.leading,spacing:8){
                        Text(q.prompt+(revealAll ? " = "+q.displayAnswer:" = ؟")).font(.system(.title2,design:.rounded).bold()).environment(\.layoutDirection,.leftToRight)
                        if revealAll && !focus{Text(q.explanation).font(.caption).foregroundStyle(.secondary)}
                        HStack{NotebookButton(question:q,title:"اشرح",compact:true);Spacer();Button{store.favorite(q)}label:{Image(systemName:store.record.favorites.contains(where:{$0.id==q.id}) ? "star.fill":"star").foregroundStyle(orange)}.buttonStyle(.plain)}
                    }
                    }.panel()
                }
                if gradual {
                    HStack {
                        Button("السابق"){group=max(0,group-1)}.disabled(group==0)
                        Spacer();Text("\(group+1) / 4")
                        Button("التالي"){group=min(3,group+1)}.disabled(group==3)
                    }.panel()
                    NavigationLink { QuizView(title:"اختبار مجموعة الحفظ",questions:shown.shuffled(),mode:.choices,timeLimit:0) } label:{Text("اختبر المجموعة").primaryButton()}
                }
                Button {
                    if speech.busy {speech.stop()}
                    else {speech.speak(shown.map { "\($0.prompt) يساوي \($0.displayAnswer)" }.joined(separator:". "),voice:voice,rate:voiceRate)}
                } label:{Label(speech.busy ? "إيقاف الصوت":"استمع للجدول",systemImage:speech.busy ? "stop.circle":"speaker.wave.2").frame(maxWidth:.infinity).padding()}
                NavigationLink {QuizSetup(topic:topic,table:topic.tableBased ? table:nil)} label:{Text("اختبر نفسي").primaryButton()}
            }.padding(18)
        }.navigationTitle(topic.tableBased ? "جدول \(table)" : "أمثلة \(topic.name)")
        .background(StudyTheme.canvas)
        .onAppear{store.lesson(topic.rawValue+"|"+String(table))}
        .onDisappear{speech.stop()}
    }
}

enum AnswerMode:String,CaseIterable,Identifiable {
    case choices="اختيارات", typed="كتابة", reverse="عكسي"
    var id:String{rawValue}
}
struct QuizSetup:View {
    let topic:Topic?
    let table:Int?
    @EnvironmentObject var store:StudyStore
    @State private var count=12
    @State private var difficulty=1
    @State private var adaptive=true
    @State private var mode:AnswerMode = .choices
    @State private var timed=false
    @State private var limit=120
    @State private var start=false
    @State private var questions:[Question]=[]
    var body:some View {
        Form {
            Section("تخصيص الاختبار") {
                Picker("طريقة الإجابة",selection:$mode){
                    Text(AnswerMode.choices.rawValue).tag(AnswerMode.choices)
                    Text(AnswerMode.typed.rawValue).tag(AnswerMode.typed)
                    if topic == .multiply || topic == nil {Text(AnswerMode.reverse.rawValue).tag(AnswerMode.reverse)}
                }
                Stepper("عدد الأسئلة: \(count)",value:$count,in:3...48)
                Toggle("صعوبة حسب مستواك",isOn:$adaptive)
                if !adaptive {Picker("الصعوبة",selection:$difficulty){ForEach(0..<4,id:\.self){n in Text(["سهل","متوسط","صعب","خبير"][n]).tag(n)}}}
                Toggle("تحدي السرعة",isOn:$timed)
                if timed {Stepper("الوقت: \(limit) ثانية",value:$limit,in:30...600,step:30)}
            }
            Section {
                Button {
                    questions=Practice.quiz(topic:topic,table:table,difficulty:adaptive ? store.difficulty(topic):difficulty,count:count,reverse:mode == .reverse)
                    start=true
                } label:{Text("ابدأ الاختبار").primaryButton()}.buttonStyle(.plain)
            }
        }.navigationTitle("إعداد الاختبار").scrollContentBackground(.hidden).background(StudyTheme.canvas).navigationDestination(isPresented:$start){
            QuizView(title:topic?.name ?? "اختبار شامل",questions:questions,mode:mode,timeLimit:timed ? limit:0)
        }
    }
}

struct QuizView:View {
    let title:String
    let questions:[Question]
    let mode:AnswerMode
    let timeLimit:Int
    @EnvironmentObject var store:StudyStore
    @AppStorage("examMode") var examMode=true
    @AppStorage("haptic") var haptic=true
    @AppStorage("animations") var animations=true
    @State private var index=0
    @State private var input=""
    @State private var options:[String]=[]
    @State private var graded=false
    @State private var correct=0
    @State private var completed=false
    @State private var entries:[Attempt]=[]
    @State private var started=Date()
    @State private var questionStarted=Date()
    @State private var now=Date()
    @State private var answerDrawing=false
    @State private var drawing=PKDrawing()
    @State private var handwritingStatus=""
    @FocusState private var focused:Bool
    private let tick=Timer.publish(every:1,on:.main,in:.common).autoconnect()
    var q:Question? {questions.indices.contains(index) ? questions[index]:nil}
    var remaining:Int {max(0,timeLimit-Int(now.timeIntervalSince(started)))}
    var body:some View {
        ScrollView {
            VStack(spacing:18) {
                if completed {
                    ProfessorMascot(happy:correct>0).frame(width:104,height:104)
                    Text(correct == questions.count ? "أداء رائع!" : "أحسنت، استمر!").font(.title.bold())
                    Text("\(correct) / \(questions.count)").font(.system(size:52,weight:.bold,design:.rounded)).foregroundStyle(purple)
                    HStack {
                        VStack{Text("\(questions.isEmpty ? 0:Int(Double(correct)/Double(questions.count)*100))%").font(.title.bold());Text("النتيجة")}
                        Spacer()
                        VStack{Text("\(Int(now.timeIntervalSince(started))) ث").font(.title.bold());Text("الوقت")}
                    }.panel()
                    Text("إجاباتك").font(.title3.bold()).frame(maxWidth:.infinity,alignment:.leading)
                    ForEach(entries){a in
                        HStack {
                            Image(systemName:a.correct ? "checkmark.circle.fill":"xmark.circle.fill").foregroundStyle(a.correct ? .green:.red)
                            VStack(alignment:.leading){
                                Text(a.question.prompt+" = "+a.question.displayAnswer).font(.headline).environment(\.layoutDirection,.leftToRight)
                                if !a.correct{Text("إجابتك: "+a.input).font(.caption);Text(a.question.explanation).font(.caption).foregroundStyle(.secondary);NotebookButton(question:a.question,wrongAnswer:a.input,title:"اشرح خطأي",compact:true)}
                            };Spacer()
                        }.panel()
                    }
                    NavigationLink {CoachView()} label:{Text("مراجعة نقاط الضعف").primaryButton()}
                } else if let q {
                    HStack {
                        Text("السؤال \(index+1) من \(questions.count)").font(.subheadline.bold())
                        Spacer()
                        if timeLimit>0 {Label("\(remaining) ث",systemImage:"timer").foregroundStyle(remaining<15 ? .red:purple)}
                    }
                    ProgressView(value:Double(index),total:Double(max(1,questions.count))).tint(purple)
                    VStack(spacing:12) {
                        Label(q.topic.name,systemImage:"sparkles").foregroundStyle(purple).font(.subheadline.bold())
                        Text(q.prompt+(q.prompt.contains("=") ? "" : " = ؟"))
                            .font(.system(size:40,weight:.bold,design:.rounded)).minimumScaleFactor(0.5).lineLimit(2)
                            .environment(\.layoutDirection,.leftToRight)
                    }.padding(24).frame(maxWidth:.infinity).background(purple.opacity(0.10),in:RoundedRectangle(cornerRadius:24))
                    if mode == .choices {
                        LazyVGrid(columns:[GridItem(.flexible()),GridItem(.flexible())],spacing:12) {
                            ForEach(options,id:\.self){value in
                                Button { input=value; grade() } label:{
                                    Text(value).font(.title2.bold()).frame(maxWidth:.infinity).padding(.vertical,22)
                                        .foregroundStyle(graded && value==q.displayAnswer ? .white:Color.primary)
                                        .background(graded && value==q.displayAnswer ? Color.green : (graded && input==value ? Color.red.opacity(0.3):Color(uiColor:.secondarySystemGroupedBackground)),in:RoundedRectangle(cornerRadius:18))
                                }.buttonStyle(.plain).disabled(graded)
                            }
                        }
                    } else {
                        TextField("اكتب الإجابة",text:$input).font(.title2.bold()).keyboardType(.numbersAndPunctuation)
                            .multilineTextAlignment(.center).focused($focused).disabled(graded).panel()
                        Button {focused=false;grade()} label:{Text("تحقق من الإجابة").primaryButton()}.disabled(graded || Question.parse(input)==nil)
                        Button{handwritingStatus="";answerDrawing=true} label:{Label("اكتب بيدك",systemImage:"pencil.line")}.disabled(graded)
                    }
                    if graded {
                        VStack(alignment:.leading,spacing:10){
                            Text(q.accepts(input) ? "إجابة صحيحة! ممتاز 👏":"لا بأس، الجواب الصحيح: "+q.displayAnswer)
                                .font(.headline).foregroundStyle(q.accepts(input) ? .green:.red)
                            Text(q.explanation).font(.subheadline)
                            if !q.accepts(input) && timeLimit==0 {
                                NotebookButton(question:q,wrongAnswer:input,title:"اشرح لي أين أخطأت")
                            }
                            Button {advance()} label:{Text(index+1==questions.count ? "عرض النتيجة":"السؤال التالي").primaryButton()}
                        }.panel()
                    } else {
                        Button("تخطي السؤال") {input="لم تجب";grade()}.font(.caption).foregroundStyle(.secondary)
                    }
                } else {Text("لا توجد أسئلة.")}
            }.padding(18)
        }.background(StudyTheme.canvas).navigationTitle(title).navigationBarTitleDisplayMode(.inline)
        .onAppear {
            if !completed {store.examActive=examMode;if options.isEmpty{started=Date();questionStarted=Date();options=q?.options ?? []}}
        }
        .onDisappear{store.examActive=false}
        .onReceive(tick){date in
            guard !completed else{return};now=date
            if timeLimit>0 && remaining<=0 {endByTime()}
        }
        .sheet(isPresented:$answerDrawing){
            VStack(spacing:12){
                DrawingPanel(drawing:$drawing,onClose:{answerDrawing=false})
                if !handwritingStatus.isEmpty{Text(handwritingStatus).font(.caption)}
                Button{recognize()}label:{Text("التعرف على الرقم").primaryButton()}
            }.padding().presentationDetents([.large])
        }
    }
    func grade(){
        guard !graded,let q else{return}
        let right=q.accepts(input)
        if right{correct+=1}
        let attempt=Attempt(date:Date(),question:q,input:input,correct:right,seconds:max(0,Date().timeIntervalSince(questionStarted)))
        entries.append(attempt);store.add(attempt);graded=true
        if haptic {UINotificationFeedbackGenerator().notificationOccurred(right ? .success:.error)}
        if animations && !UIAccessibility.isReduceMotionEnabled { withAnimation(.easeInOut(duration:0.22)) { graded=true } }
    }
    func advance(){
        if index+1>=questions.count {finish();return}
        index+=1;graded=false;input="";drawing=PKDrawing();handwritingStatus="";questionStarted=Date();options=q?.options ?? []
    }
    func finish(){
        guard !completed else{return}
        now=Date();completed=true;store.examActive=false
        store.finish(Session(date:now,label:title,correct:correct,total:questions.count,seconds:now.timeIntervalSince(started)))
    }
    func endByTime(){
        guard !completed else{return}
        if !graded {input="انتهى الوقت";grade()}
        for remainingQ in questions.dropFirst(index+1){
            let a=Attempt(date:Date(),question:remainingQ,input:"انتهى الوقت",correct:false,seconds:0)
            entries.append(a);store.add(a)
        }
        finish()
    }
    func recognize(){
        guard !drawing.bounds.isEmpty else{handwritingStatus="اكتب رقمًا أولًا";return}
        let image=drawing.image(from:drawing.bounds.insetBy(dx:-12,dy:-12),scale:2)
        guard let cg=image.cgImage else{return}
        let request=VNRecognizeTextRequest()
        request.recognitionLevel = .accurate
        do {
            try VNImageRequestHandler(cgImage:cg).perform([request])
            let text=request.results?.compactMap{$0.topCandidates(1).first?.string}.joined() ?? ""
            if Question.parse(text) != nil {input=text;answerDrawing=false;drawing=PKDrawing()}
            else {handwritingStatus="لم أتعرف على الرقم. حاول مجددًا أو اكتب الإجابة."}
        }catch{handwritingStatus="تعذر التعرف على الكتابة."}
    }
}

struct CoachView:View {
    @EnvironmentObject var store:StudyStore
    var body:some View {
        ScrollView {
            VStack(alignment:.leading,spacing:16){
                VStack(alignment:.leading,spacing:10){
                    Label("مدربك الذكي",systemImage:"brain.head.profile").font(.title2.bold()).foregroundStyle(purple)
                    Text("تمارين حسب دقتك وسرعتك، مع إعادة الأسئلة الصعبة في الوقت المناسب.")
                    Text("جاهزة للمراجعة: \(store.due.count)").font(.headline).foregroundStyle(aqua)
                    NavigationLink{QuizView(title:"تدريب ذكي",questions:store.smartQuiz(),mode:.choices,timeLimit:0)}label:{Text("ابدأ التدريب الذكي").primaryButton()}
                }.panel()
                if !store.pending.isEmpty {
                    NavigationLink{
                        QuizView(title:"اختبار الأخطاء",questions:store.pending.map(\.question).shuffled(),mode:.typed,timeLimit:0)
                    }label:{Label("اختبر أخطائي",systemImage:"arrow.clockwise").primaryButton()}
                }
                Text("دفتر الأخطاء").font(.title3.bold())
                if store.record.mistakes.isEmpty{Text("رائع! لا توجد أخطاء مسجلة بعد.").panel()}
                ForEach(store.record.mistakes.sorted{$0.failures>$1.failures}){m in
                    VStack(alignment:.leading,spacing:6){
                        HStack{Text(m.question.prompt+" = "+m.question.displayAnswer).font(.headline).environment(\.layoutDirection,.leftToRight);Spacer();Image(systemName:m.mastered ? "checkmark.seal.fill":"exclamationmark.circle").foregroundStyle(m.mastered ? .green:orange)}
                        Text("آخر إجابة: \(m.lastAnswer) • أخطاء: \(m.failures)").font(.caption)
                        Text(m.question.explanation).font(.caption).foregroundStyle(.secondary)
                        NotebookButton(question:m.question,wrongAnswer:m.lastAnswer,title:"حل المسألة خطوة بخطوة",compact:true)
                        Text(m.due<=Date() ? "حان وقت المراجعة" : "المراجعة التالية: "+m.due.formatted(date:.abbreviated,time:.omitted)).font(.caption).foregroundStyle(purple)
                    }.panel()
                }
                if !store.record.favorites.isEmpty{
                    Text("المفضلة").font(.title3.bold())
                    NavigationLink{QuizView(title:"المفضلة",questions:store.record.favorites.shuffled(),mode:.typed,timeLimit:0)}label:{Text("اختبار المفضلة").primaryButton()}
                    ForEach(store.record.favorites){q in HStack{Text(q.prompt+" = "+q.displayAnswer);Spacer();Button{store.favorite(q)}label:{Image(systemName:"star.fill").foregroundStyle(orange)}}.panel()}
                }
            }.padding(18)
        }.navigationTitle("المدرب").background(StudyTheme.canvas)
    }
}

struct StatsView:View {
    @EnvironmentObject var store:StudyStore
    struct DayResult:Identifiable { let date:Date; let right:Int; let wrong:Int; var id:Date{date} }
    var weekly:[DayResult] {
        let cal=Calendar.current
        return (0..<7).reversed().map {offset in
            let day=cal.date(byAdding:.day,value:-offset,to:Date()) ?? Date()
            let rows=store.record.attempts.filter{cal.isDate($0.date,inSameDayAs:day)}
            return DayResult(date:day,right:rows.filter(\.correct).count,wrong:rows.filter{!$0.correct}.count)
        }
    }
    var body:some View {
        ScrollView{
            VStack(alignment:.leading,spacing:18){
                HStack{
                    VStack(alignment:.leading){Text("مستواك \(store.level)").font(.title2.bold());Text("\(store.xp) نقطة خبرة").foregroundStyle(.secondary)}
                    Spacer();Image(systemName:"trophy.fill").font(.system(size:44)).foregroundStyle(orange)
                }.panel()
                HStack{
                    VStack{Text("\(store.accuracy())%").font(.title.bold()).foregroundStyle(aqua);Text("الدقة")}
                    Spacer();VStack{Text("\(store.streak)").font(.title.bold()).foregroundStyle(orange);Text("أيام متتالية")}
                    Spacer();VStack{Text("\(store.record.sessions.count)").font(.title.bold()).foregroundStyle(purple);Text("اختبارات")}
                }.panel()
                NavigationLink {QuizView(title:"مواجهة الزعيم",questions:store.smartQuiz(count:24),mode:.typed,timeLimit:180)} label:{Label("مواجهة الزعيم",systemImage:"bolt.shield").primaryButton()}
                VStack(alignment:.leading,spacing:12){
                    Text("الأداء خلال 7 أيام").font(.headline)
                    ForEach(weekly){row in
                        HStack(spacing:8){
                            Text(row.date.formatted(.dateTime.weekday(.abbreviated))).font(.caption).frame(width:65,alignment:.leading)
                            GeometryReader{g in
                                let total=max(1,row.right+row.wrong)
                                HStack(spacing:0){
                                    Rectangle().fill(aqua).frame(width:g.size.width*CGFloat(row.right)/CGFloat(total))
                                    Rectangle().fill(.red.opacity(0.7)).frame(width:g.size.width*CGFloat(row.wrong)/CGFloat(total))
                                }.background(Color.secondary.opacity(0.12)).clipShape(Capsule())
                            }.frame(height:13)
                            Text("\(row.right)✓  \(row.wrong)✗").font(.caption.monospacedDigit())
                        }
                    }
                    Text("الأخضر: صحيح • الأحمر: خطأ").font(.caption).foregroundStyle(.secondary)
                }.panel()
                Text("تقويم التدريب").font(.title3.bold())
                StudyCalendar(attempts:store.record.attempts)
                Text("إنجازاتك").font(.title3.bold())
                LazyVGrid(columns:[GridItem(.adaptive(minimum:115),spacing:10)],spacing:10){
                    achievement("البداية","star.fill",store.record.attempts.count>0)
                    achievement("100 نقطة","bolt.fill",store.xp>=100)
                    achievement("ثلاثة أيام","flame.fill",store.streak>=3)
                    achievement("اختبار كامل","trophy.fill",store.record.sessions.contains{$0.score==100})
                }
                Text("خريطة الإتقان").font(.title3.bold())
                ForEach(Topic.allCases){t in
                    VStack(alignment:.leading,spacing:6){
                        HStack{Text(t.name);Spacer();Text("\(store.accuracy(t))%").font(.caption)}
                        ProgressView(value:Double(store.accuracy(t)),total:100).tint(t.tint)
                    }.panel()
                }
                Text("الترتيب الشخصي").font(.title3.bold())
                if store.record.sessions.isEmpty {Text("سيظهر ترتيب نتائجك بعد أول اختبار.").panel()}
                ForEach(Array(store.record.sessions.sorted{a,b in a.score==b.score ? a.seconds<b.seconds : a.score>b.score}.prefix(20).enumerated()),id:\.element.id){i,s in
                    HStack{Text("#\(i+1)").bold().foregroundStyle(orange); VStack(alignment:.leading){Text(s.label).font(.headline);Text(s.date.formatted(date:.abbreviated,time:.shortened)).font(.caption).foregroundStyle(.secondary)};Spacer();Text("\(s.score)%").font(.headline).foregroundStyle(aqua)}.panel()
                }
            }.padding(18)
        }.navigationTitle("إنجازاتي").background(StudyTheme.canvas)
    }
    func achievement(_ label:String,_ icon:String,_ earned:Bool)->some View{
        VStack(spacing:7){
            Image(systemName:earned ? icon:"lock.fill").font(.title2).foregroundStyle(earned ? orange:Color.secondary)
            Text(label).font(.caption.bold()).multilineTextAlignment(.center)
            Text(earned ? "مكتسب":"قريبًا").font(.caption2).foregroundStyle(.secondary)
        }.padding(12).frame(maxWidth:.infinity).background(StudyTheme.card,in:RoundedRectangle(cornerRadius:17))
    }
}

struct BackupDocument:FileDocument {
    static var readableContentTypes:[UTType]{[.json]}
    var data:Data
    init(data:Data){self.data=data}
    init(configuration:ReadConfiguration)throws{data=configuration.file.regularFileContents ?? Data()}
    func fileWrapper(configuration:WriteConfiguration)throws->FileWrapper{FileWrapper(regularFileWithContents:data)}
}
struct SettingsView:View {
    @EnvironmentObject var store:StudyStore
    @AppStorage("appearance") var appearance="light"
    @AppStorage("largeText") var largeText=false
    @AppStorage("dailyGoal") var dailyGoal=20
    @AppStorage("haptic") var haptic=true
    @AppStorage("animations") var animations=true
    @AppStorage("focusMode") var focusMode=false
    @AppStorage("examMode") var examMode=true
    @AppStorage("reminders") var reminders=false
    @State private var export=false
    @State private var importFile=false
    @State private var backup=BackupDocument(data:Data())
    @State private var confirmRestore=false
    @State private var restored:Record?
    @State private var status=""
    @State private var scan=false
    var body:some View {
        Form{
            Section("المظهر"){
                Picker("لون الواجهة",selection:$appearance){
                    Text("فاتح وحيوي").tag("light")
                    Text("داكن").tag("dark")
                    Text("حسب الجهاز").tag("auto")
                }
                Toggle("خط كبير",isOn:$largeText)
                Toggle("الاهتزاز عند الإجابة",isOn:$haptic)
                Toggle("الاحتفالات والحركات",isOn:$animations)
            }
            Section("صوت المعلم"){
                VoiceSettings()
            }
            Section("التدريب"){
                Stepper("الهدف اليومي: \(dailyGoal) سؤال",value:$dailyGoal,in:5...100,step:5)
                Toggle("وضع التركيز",isOn:$focusMode)
                Toggle("اختبار حقيقي بدون حاسبة",isOn:$examMode)
                Toggle("تذكير يومي 7 مساءً",isOn:$reminders)
                    .onChange(of:reminders){enabled in configureReminder(enabled)}
                NavigationLink{ScannerView()}label:{Label("مسح مسألة من صورة",systemImage:"camera")}
            }
            Section("النسخ الاحتياطي"){
                Button{do{backup=BackupDocument(data:try JSONEncoder().encode(store.record));export=true}catch{status="تعذر تجهيز النسخة."}}label:{Label("تصدير تقدمي",systemImage:"square.and.arrow.up")}
                Button{importFile=true}label:{Label("استعادة نسخة احتياطية",systemImage:"square.and.arrow.down")}
                if !status.isEmpty{Text(status).font(.caption)}
            }
            Section("حول التطبيق"){Text("MAZEN Math • 1.2.0");Text("يعمل محليًا، دون حساب أو اشتراك.").foregroundStyle(.secondary)}
        }.navigationTitle("الإعدادات").scrollContentBackground(.hidden).background(StudyTheme.canvas)
        .fileExporter(isPresented:$export,document:backup,contentType:.json,defaultFilename:"MAZEN-Math-Backup"){result in
            switch result{case .success:status="تم تصدير النسخة.";case .failure:status="فشل تصدير النسخة."}
        }
        .fileImporter(isPresented:$importFile,allowedContentTypes:[.json]){result in
            do{
                let url=try result.get()
                let opened=url.startAccessingSecurityScopedResource()
                defer{if opened{url.stopAccessingSecurityScopedResource()}}
                let data=try Data(contentsOf:url)
                guard data.count<=30_000_000 else{throw CocoaError(.fileReadTooLarge)}
                let decoded=try JSONDecoder().decode(Record.self,from:data)
                guard decoded.isValid else{throw CocoaError(.fileReadCorruptFile)}
                restored=decoded;confirmRestore=true
            }catch{status="الملف ليس نسخة احتياطية صالحة."}
        }
        .confirmationDialog("سيتم استبدال تقدمك الحالي بالنسخة المستوردة.",isPresented:$confirmRestore,titleVisibility:.visible){
            Button("استعادة النسخة",role:.destructive){if let restored{store.record=restored;store.persist();status="تمت الاستعادة."}}
            Button("إلغاء",role:.cancel){}
        }
    }
    func configureReminder(_ enabled:Bool){
        let center=UNUserNotificationCenter.current()
        if !enabled{center.removePendingNotificationRequests(withIdentifiers:["daily-practice"]);return}
        center.requestAuthorization(options:[.alert,.badge]){granted,_ in
            DispatchQueue.main.async{
                if granted && reminders{
                    let content=UNMutableNotificationContent();content.title="وقت تدريب MAZEN Math";content.body="مسائل قليلة اليوم تصنع فرقًا كبيرًا."
                    let trigger=UNCalendarNotificationTrigger(dateMatching:DateComponents(hour:19,minute:0),repeats:true)
                    center.add(UNNotificationRequest(identifier:"daily-practice",content:content,trigger:trigger)){error in
                        if error != nil {DispatchQueue.main.async{reminders=false;status="تعذر جدولة التذكير."}}
                    }
                }else if !granted{reminders=false;status="يمكنك تفعيل الإشعارات من إعدادات الآيفون."}
            }
        }
    }
}

struct DrawingCanvas:UIViewRepresentable {
    @Binding var drawing:PKDrawing
    var color:UIColor
    var eraser:Bool
    final class Coordinator:NSObject,PKCanvasViewDelegate{
        var parent:DrawingCanvas
        init(_ parent:DrawingCanvas){self.parent=parent}
        func canvasViewDrawingDidChange(_ canvasView:PKCanvasView){parent.drawing=canvasView.drawing}
    }
    func makeCoordinator()->Coordinator{Coordinator(self)}
    func makeUIView(context:Context)->PKCanvasView{
        let canvas=PKCanvasView()
        canvas.drawingPolicy = .anyInput
        canvas.backgroundColor = .white
        canvas.isOpaque = true
        canvas.isScrollEnabled = false
        canvas.minimumZoomScale=1;canvas.maximumZoomScale=1
        canvas.delegate=context.coordinator
        canvas.drawing=drawing
        return canvas
    }
    func updateUIView(_ uiView:PKCanvasView,context:Context){
        context.coordinator.parent=self
        if uiView.drawing.dataRepresentation() != drawing.dataRepresentation(){uiView.drawing=drawing}
        uiView.tool = eraser ? PKEraserTool(.vector) : PKInkingTool(.pen,color:color,width:5)
    }
}
struct DrawingPanel:View {
    @Binding var drawing:PKDrawing
    let onClose:()->Void
    @State private var color:UIColor = .black
    @State private var eraser=false
    @State private var clearDrawing=false
    var body:some View {
        VStack(spacing:8){
            HStack{
                Text("الرسام").font(.headline);Spacer()
                Button("مسح"){clearDrawing=true}.font(.caption)
                Button(action:onClose){Image(systemName:"xmark.circle.fill").font(.title2)}.accessibilityLabel("إغلاق الرسام")
            }
            HStack(spacing:14){
                ForEach([UIColor.black,.systemBlue,.systemPurple,.systemRed,.systemGreen],id:\.self){c in
                    Button{color=c;eraser=false}label:{
                        Circle().fill(Color(uiColor:c)).frame(width:27,height:27)
                            .overlay(Circle().strokeBorder(color==c && !eraser ? Color.orange:.clear,lineWidth:3))
                    }.accessibilityLabel("لون القلم")
                }
                Spacer(minLength:0)
                Button{eraser.toggle()}label:{Image(systemName:"eraser").foregroundStyle(eraser ? orange:purple)}.accessibilityLabel(eraser ? "القلم":"الممحاة")
            }
            DrawingCanvas(drawing:$drawing,color:color,eraser:eraser)
                .clipShape(RoundedRectangle(cornerRadius:14))
                .overlay(RoundedRectangle(cornerRadius:14).strokeBorder(Color.gray.opacity(0.25)))
        }.padding(12).frame(maxHeight:.infinity).background(StudyTheme.canvas)
        .confirmationDialog("مسح محتوى الرسام؟",isPresented:$clearDrawing,titleVisibility:.visible){
            Button("مسح الكل",role:.destructive){drawing=PKDrawing()}
            Button("إلغاء",role:.cancel){}
        }.accessibilityIdentifier("drawing.panel")
    }
}

struct CalculatorView:View{
    let onClose:()->Void
    @State private var expression=""
    @State private var answer=""
    let keys=["C","⌫","(",")","√","^","%","÷","7","8","9","×","4","5","6","−","1","2","3","+","0",".","="]
    var body:some View{
        ScrollView(.vertical){
        VStack(spacing:8){
            HStack{Text("الحاسبة").font(.headline);Spacer();Button(action:onClose){Image(systemName:"xmark.circle.fill")}.accessibilityLabel("إغلاق الحاسبة")}
            VStack(alignment:.trailing,spacing:3){
                Text(expression.isEmpty ? "0":expression).font(.subheadline.monospacedDigit()).lineLimit(2)
                Text(answer).font(.title2.bold().monospacedDigit()).lineLimit(1).accessibilityIdentifier("calculator.result")
            }.frame(maxWidth:.infinity,alignment:.trailing).padding(8).background(Color.secondary.opacity(0.09),in:RoundedRectangle(cornerRadius:10))
            LazyVGrid(columns:Array(repeating:GridItem(.flexible(),spacing:4),count:4),spacing:4){
                ForEach(keys,id:\.self){key in
                    Button{press(key)}label:{
                        Text(key).font(.system(size:17,weight:.semibold)).frame(maxWidth:.infinity).frame(height:36)
                            .background(key=="=" ? purple:Color(uiColor:.tertiarySystemGroupedBackground),in:RoundedRectangle(cornerRadius:7))
                            .foregroundStyle(key=="=" ? .white:Color.primary)
                    }.buttonStyle(.plain)
                }
            }
        }.padding(10)
        }.background(.regularMaterial,in:RoundedRectangle(cornerRadius:18)).shadow(radius:7)
        .environment(\.layoutDirection,.leftToRight).accessibilityIdentifier("calculator.panel")
    }
    func press(_ key:String){
        if key=="C"{expression="";answer=""}
        else if key=="⌫"{if !expression.isEmpty{expression.removeLast()};answer=""}
        else if key=="="{
            var parser=ArithmeticParser(expression)
            answer=parser.run().map(Question.format) ?? "خطأ"
        }else if expression.count<100{expression+=key;answer=""}
    }
}

struct CameraPicker:UIViewControllerRepresentable{
    let source:UIImagePickerController.SourceType
    let onImage:(UIImage)->Void
    @Environment(\.dismiss) var dismiss
    final class Coordinator:NSObject,UINavigationControllerDelegate,UIImagePickerControllerDelegate{
        let parent:CameraPicker
        init(_ parent:CameraPicker){self.parent=parent}
        func imagePickerController(_ picker:UIImagePickerController,didFinishPickingMediaWithInfo info:[UIImagePickerController.InfoKey:Any]){
            if let image=info[.originalImage] as? UIImage{parent.onImage(image)}
            parent.dismiss()
        }
        func imagePickerControllerDidCancel(_ picker:UIImagePickerController){parent.dismiss()}
    }
    func makeCoordinator()->Coordinator{Coordinator(self)}
    func makeUIViewController(context:Context)->UIImagePickerController{
        let picker=UIImagePickerController()
        picker.sourceType=source;picker.delegate=context.coordinator;return picker
    }
    func updateUIViewController(_ uiViewController:UIImagePickerController,context:Context){}
}
struct ScannerView:View{
    @State private var showPicker=false
    @State private var source:UIImagePickerController.SourceType = .photoLibrary
    @State private var expression=""
    @State private var result=""
    var body:some View{
        ScrollView{
            VStack(alignment:.leading,spacing:16){
                Text("صوّر مسألة حسابية أو اختر صورة. راجع النص الذي قرأه التطبيق قبل الحل.").panel()
                if UIImagePickerController.isSourceTypeAvailable(.camera){
                    Button{source = .camera;showPicker=true}label:{Label("التقاط صورة",systemImage:"camera").primaryButton()}
                }
                Button{source = .photoLibrary;showPicker=true}label:{Label("اختيار صورة",systemImage:"photo").primaryButton()}
                TextField("مثال: 8 × 7",text:$expression).font(.title2).panel().environment(\.layoutDirection,.leftToRight)
                Button{
                    let text=expression.components(separatedBy:"=").first ?? expression
                    var parser=ArithmeticParser(text)
                    result=parser.run().map{"الناتج = "+Question.format($0)} ?? "تحقق من النص. يدعم الجمع والطرح والضرب والقسمة والأسس والجذور والأقواس والنسبة المئوية."
                }label:{Text("احسب").primaryButton()}
                if !result.isEmpty{Text(result).font(.headline).panel()}
            }.padding(18)
        }.navigationTitle("مسح مسألة").background(StudyTheme.canvas)
        .sheet(isPresented:$showPicker){CameraPicker(source:source,onImage:read)}
    }
    func read(_ image:UIImage){
        guard let cg=image.cgImage else{result="تعذرت قراءة الصورة.";return}
        let request=VNRecognizeTextRequest()
        request.recognitionLevel = .accurate
        if let languages=try? request.supportedRecognitionLanguages(),languages.contains("ar-SA"){request.recognitionLanguages=["ar-SA","en-US"]}
        do{
            let orientation:CGImagePropertyOrientation
            switch image.imageOrientation {
            case .up:orientation = .up;case .down:orientation = .down;case .left:orientation = .left;case .right:orientation = .right
            case .upMirrored:orientation = .upMirrored;case .downMirrored:orientation = .downMirrored;case .leftMirrored:orientation = .leftMirrored;case .rightMirrored:orientation = .rightMirrored
            @unknown default:orientation = .up
            }
            try VNImageRequestHandler(cgImage:cg,orientation:orientation).perform([request])
            let lines=request.results?.compactMap{$0.topCandidates(1).first?.string} ?? []
            expression=lines.first(where:{$0.contains("+") || $0.contains("×") || $0.contains("÷") || $0.contains("-") || $0.contains("*") || $0.contains("/") || $0.contains("√") || $0.contains("^")}) ?? lines.first ?? ""
            result=expression.isEmpty ? "لم أتعرف على نص واضح.":"راجع المسألة ثم اضغط احسب."
        }catch{result="تعذر التعرف على النص."}
    }
}
