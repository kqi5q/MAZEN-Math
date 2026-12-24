import SwiftUI
import AVFoundation
import UIKit

private let notebookPurple=Color(red:0.45,green:0.30,blue:0.84)
private let notebookInk=Color(red:0.15,green:0.28,blue:0.57)

struct NotebookButton:View {
    @Environment(\.colorScheme) private var scheme
    let question:Question
    var wrongAnswer:String? = nil
    var title:String="الدفتر الذكي"
    var compact=false
    @State private var options=false
    @State private var half=false
    @State private var full=false
    var body:some View{
        Button{options=true}label:{
            if compact{Label(title,systemImage:"book.pages").font(.subheadline.bold()).foregroundStyle(notebookPurple)}
            else{Label(title,systemImage:"book.pages").primaryButton()}
        }.buttonStyle(.plain)
        .confirmationDialog("اختر مساحة الدفتر",isPresented:$options,titleVisibility:.visible){
            Button("نصف الشاشة"){half=true}
            Button("ملء الشاشة"){full=true}
            Button("إلغاء",role:.cancel){}
        }
        .sheet(isPresented:$half){
            NotebookView(question:question,wrongAnswer:wrongAnswer,onClose:{half=false})
                .preferredColorScheme(scheme)
                .presentationDetents([.medium,.large]).presentationDragIndicator(.visible)
        }
        .fullScreenCover(isPresented:$full){
            NotebookView(question:question,wrongAnswer:wrongAnswer,onClose:{full=false}).preferredColorScheme(scheme)
        }
    }
}

struct NotebookLaunch:View {
    @Environment(\.colorScheme) private var scheme
    let topic:Topic
    @State private var first="53"
    @State private var second="62"
    @State private var sample:Question?
    @State private var status=""
    @State private var choose=false
    @State private var half=false
    @State private var full=false
    var canCustom:Bool{[.multiply,.add,.subtract,.divide,.mental].contains(topic)}
    var body:some View{
        ScrollView{
            VStack(alignment:.leading,spacing:14){
                Label("الدفتر الذكي: "+topic.name,systemImage:"book.pages").font(.title2.bold()).foregroundStyle(notebookPurple)
                Text("شاهد كل رقم يُكتب تدريجيًا، ثم طبّق الطريقة بنفسك.").font(.subheadline)
                if canCustom{
                    VStack(alignment:.leading,spacing:10){
                        Text("أدخل العددين").font(.headline)
                        HStack{
                            TextField("العدد الأول",text:$first).keyboardType(.numberPad).textFieldStyle(.roundedBorder)
                            Text(topic.symbol).font(.title2.bold())
                            TextField("العدد الثاني",text:$second).keyboardType(.numberPad).textFieldStyle(.roundedBorder)
                        }.environment(\.layoutDirection,.leftToRight)
                        Text("أعداد صحيحة من 0 إلى 999999.").font(.caption).foregroundStyle(.secondary)
                        Button{
                            guard let a=Question.parse(first),let b=Question.parse(second),a.isFinite,b.isFinite,a.rounded()==a,b.rounded()==b,a>=0,b>=0,a<=999999,b<=999999,let q=NotebookPlan.custom(topic,Int(a),Int(b))else{status="أدخل عددين صحيحين صالحين؛ لا يمكن القسمة على صفر.";return}
                            status="";sample=q;choose=true
                        }label:{Text("اشرح مسألتي").primaryButton()}.accessibilityIdentifier("notebook.explain")
                        if !status.isEmpty{Text(status).font(.caption).foregroundStyle(.red)}
                    }.panel()
                }
                Button{
                    sample=example();choose=true
                }label:{Label("مثال تدريبي جاهز",systemImage:"play.circle").primaryButton()}.accessibilityIdentifier("notebook.example")
            }.padding(18)
        }.navigationTitle("الشرح").background(StudyTheme.canvas)
        .confirmationDialog("مساحة الدفتر",isPresented:$choose,titleVisibility:.visible){
            Button("نصف الشاشة"){half=true}
            Button("ملء الشاشة"){full=true}
            Button("إلغاء",role:.cancel){}
        }
        .sheet(isPresented:$half){if let sample{NotebookView(question:sample,onClose:{half=false}).preferredColorScheme(scheme).presentationDetents([.medium,.large]).presentationDragIndicator(.visible)}}
        .fullScreenCover(isPresented:$full){if let sample{NotebookView(question:sample,onClose:{full=false}).preferredColorScheme(scheme)}}
        .onAppear{
            if topic == .divide{first="528";second="24"}
            if topic == .subtract{first="502";second="178"}
            if topic == .add || topic == .mental{first="287";second="156"}
        }
    }
    func example()->Question{
        switch topic{
        case .multiply:return NotebookPlan.custom(topic,53,62)!
        case .divide:return NotebookPlan.custom(topic,528,24)!
        case .add,.mental:return NotebookPlan.custom(topic,287,156)!
        case .subtract:return NotebookPlan.custom(topic,502,178)!
        default:return Practice.make(topic,7,9)
        }
    }
}

enum NotebookDetail:String,CaseIterable,Identifiable{
    case detailed="مفصل جدًا",normal="متوسط",quick="سريع"
    var id:String{rawValue}
    var secondsPerCharacter:Double{
        switch self{case .detailed:return 0.13;case .normal:return 0.08;case .quick:return 0.035}
    }
    var minimumHold:Double{
        switch self{case .detailed:return 5;case .normal:return 3;case .quick:return 1.5}
    }
}
struct NotebookView:View {
    @EnvironmentObject var store:StudyStore
    @AppStorage("tutorEnabled") private var speechEnabled=true
    @AppStorage("tutorVoice") private var voice=""
    @AppStorage("tutorRate") private var voiceRate=1.0
    @AppStorage("animations") private var animations=true
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    let question:Question
    let wrongAnswer:String?
    let onClose:()->Void
    @State private var plan:NotebookPlan
    @State private var diagnosis:String?
    @State private var index=0
    @State private var elapsed=0.0
    @State private var playing=true
    @State private var detail:NotebookDetail = .detailed
    @State private var speed=1.0
    @StateObject private var speaker=TutorSpeech()
    @State private var practice:Question?
    @State private var input=""
    @State private var practiceResult:Bool?
    @State private var practiceStarted=Date()
    @State private var verifyInput=""
    @State private var verifyMessage=""
    @State private var checkMode=true
    @State private var checked=false
    @State private var answeredCorrectly=false
    @State private var firstMissed:String?
    @State private var verifiedSteps=Set<Int>()
    @FocusState private var focused:Bool
    private let ticker=Timer.publish(every:0.10,on:.main,in:.common).autoconnect()
    init(question:Question,wrongAnswer:String?=nil,onClose:@escaping()->Void){
        self.question=question;self.wrongAnswer=wrongAnswer;self.onClose=onClose
        _plan=State(initialValue:NotebookPlan.make(question))
        _diagnosis=State(initialValue:wrongAnswer.map{NotebookPlan.diagnosis(question,$0)})
    }
    private var frame:NotebookStep {plan.steps[index]}
    private var previous:[[String]]? {index>0 ? plan.steps[index-1].grid:nil}
    private var changed:[NotebookCell] {
        var cells:[NotebookCell]=[]
        for r in frame.grid.indices{for col in frame.grid[r].indices.reversed(){
            let old=previous.flatMap{p in p.indices.contains(r) && p[r].indices.contains(col) ? p[r][col]:nil}
            if !frame.grid[r][col].isEmpty && frame.grid[r][col] != old{cells.append(NotebookCell(row:r,column:col))}
        }}
        return cells
    }
    private var charCount:Int {changed.reduce(0){$0+frame.grid[$1.row][$1.column].count}}
    private var duration:Double {Double(charCount)*detail.secondsPerCharacter}
    private var hold:Double {detail.minimumHold}
    private var awaiting:Bool {checkMode && frame.needsVerification && !checked}
    private var shownDetail:String {
        awaiting ? "انظر إلى الأرقام والأسهم الملوّنة. جرّب هذه العملية قبل أن يكشف المعلم الحل." : frame.detail
    }
    private var narration:String {
        awaiting ? frame.title+". "+(frame.checkPrompt ?? "")+" خذ وقتك." : frame.title+". "+frame.detail
    }
    private var revealCharacters:Int {
        if !animations || reduceMotion{return charCount}
        // Writing follows the active utterance and never forces the next step.
        let timerCount=Int(elapsed/detail.secondsPerCharacter)
        let spokenCount=speechEnabled && speaker.busy ? Int(Double(charCount)*speaker.progress) : 0
        return min(charCount,max(timerCount,spokenCount))
    }
    private var writingComplete:Bool {revealCharacters>=charCount}
    private var speechComplete:Bool {!speechEnabled || !speaker.busy}
    private var canAdvance:Bool {NotebookProgress.canAdvance(writingComplete:writingComplete,speechComplete:speechComplete,requiresAnswer:checkMode && frame.needsVerification,answered:checked)}
    private var finalStep:Bool {index+1==plan.steps.count}
    private var complete:Bool {finalStep && canAdvance}
    var body:some View{
        GeometryReader{geometry in
            VStack(spacing:0){
                HStack(spacing:10){
                    VStack(alignment:.leading,spacing:3){
                        Text("دفتر الأستاذ مازن").font(.headline.bold()).foregroundStyle(notebookPurple)
                        Text(plan.question.topic.name).font(.caption).foregroundStyle(.secondary)
                    }
                    Spacer(minLength:4)
                    Button{
                        speechEnabled.toggle()
                        if !speechEnabled{speaker.stop()}
                    }label:{Image(systemName:speechEnabled ? "speaker.wave.2.fill":"speaker.slash").font(.title2).frame(width:44,height:44)}
                    .accessibilityLabel(speechEnabled ? "إيقاف الشرح الصوتي":"تشغيل الشرح الصوتي").accessibilityIdentifier("notebook.voice")
                    Button(action:onClose){Image(systemName:"xmark.circle.fill").font(.title2).frame(width:44,height:44)}
                        .accessibilityLabel("إغلاق").accessibilityIdentifier("notebook.close")
                }.padding(.horizontal,14).padding(.vertical,5)
                Divider()
                ScrollView(.vertical){
                    VStack(alignment:.leading,spacing:14){
                        if let diagnosis{
                            DisclosureGroup{Text(diagnosis).font(.subheadline).padding(.top,7)}label:{
                                Label("لنكتشف خطوة الخطأ معًا",systemImage:"magnifyingglass").font(.headline).foregroundStyle(notebookPurple)
                            }.panel()
                        }
                        Text(plan.question.prompt).font(.system(.title2,design:.monospaced).bold())
                            .minimumScaleFactor(0.55).multilineTextAlignment(.center).frame(maxWidth:.infinity,alignment:.center)
                            .environment(\.layoutDirection,.leftToRight).accessibilityIdentifier("notebook.problem")
                        if practice==nil{
                            NotebookPaper(frame:frame,changed:changed,revealCount:revealCharacters,showsPen:animations && !reduceMotion && playing)
                                .accessibilityIdentifier("notebook.paper")
                            HStack(spacing:12){
                                Circle().fill(notebookPurple).frame(width:9,height:9);Text("الرقم الحالي")
                                Circle().fill(Color.orange).frame(width:9,height:9);Text("الحمل والاستلاف")
                            }.font(.caption2).foregroundStyle(.secondary).frame(maxWidth:.infinity)
                            VStack(alignment:.leading,spacing:7){
                                HStack{Text("الخطوة \(index+1) من \(plan.steps.count)").font(.caption.bold()).foregroundStyle(notebookPurple);Spacer();if speaker.busy{Label("المعلم يشرح",systemImage:"waveform").font(.caption).foregroundStyle(.secondary)}}
                                Text(frame.title).font(.title3.bold()).accessibilityIdentifier("notebook.stepTitle")
                                Text(shownDetail).font(.body).fixedSize(horizontal:false,vertical:true)
                            }.panel()
                            if speaker.unavailable{Text("الصوت العربي غير متاح على الجهاز. الشرح المكتوب مستمر.").font(.caption).foregroundStyle(.orange)}
                            if checkMode,let prompt=frame.checkPrompt,let expected=frame.checkAnswer{
                                VStack(alignment:.leading,spacing:10){
                                    Label("تأكد بنفسك",systemImage:"lightbulb.fill").font(.headline).foregroundStyle(notebookPurple)
                                    Text(prompt).font(.headline)
                                    TextField("إجابتك",text:$verifyInput).keyboardType(.numbersAndPunctuation).textFieldStyle(.roundedBorder).focused($focused)
                                        .disabled(checked).accessibilityIdentifier("notebook.stepAnswer")
                                    HStack{
                                        Button("تحقق"){gradeStep(expected)}.buttonStyle(.borderedProminent)
                                            .disabled(checked || Question.parse(verifyInput)==nil)
                                            .accessibilityIdentifier("notebook.check")
                                        if !checked{Button("أرني الحل"){revealStep(expected)}.buttonStyle(.bordered)}
                                    }
                                    if !verifyMessage.isEmpty{Text(verifyMessage).font(.subheadline).foregroundStyle(answeredCorrectly ? .green:.orange).accessibilityIdentifier("notebook.feedback")}
                                }.panel()
                            }
                            if complete{
                                VStack(alignment:.leading,spacing:10){
                                    Label("أحسنت! انتهى الشرح",systemImage:"checkmark.seal.fill").font(.headline).foregroundStyle(.green)
                                    Text(plan.summary)
                                    if checkMode{Text("خطوات أجبت عنها بنفسك: \(verifiedSteps.count)").font(.caption).foregroundStyle(.secondary)}
                                    if let firstMissed{Text("أول خطوة احتجت مساعدة فيها: \(firstMissed).").font(.subheadline).foregroundStyle(.orange)}
                                    Button{beginPractice()}label:{Label("طبّق بنفسك بأرقام جديدة",systemImage:"pencil.and.list.clipboard").primaryButton()}
                                    Button{restart()}label:{Label("أعد الشرح",systemImage:"arrow.clockwise").frame(maxWidth:.infinity)}
                                }.panel()
                            }
                        }else if let practice{
                            VStack(alignment:.leading,spacing:12){
                                Label("دورك الآن",systemImage:"star.fill").font(.title3.bold()).foregroundStyle(notebookPurple)
                                Text(practice.prompt+(practice.prompt.contains("=") ? "":" = ؟")).font(.system(size:32,weight:.bold,design:.rounded)).minimumScaleFactor(0.5).frame(maxWidth:.infinity).environment(\.layoutDirection,.leftToRight)
                                TextField("اكتب إجابتك",text:$input).keyboardType(.numbersAndPunctuation).textFieldStyle(.roundedBorder).focused($focused).disabled(practiceResult != nil)
                                if practiceResult==nil{
                                    Button{gradePractice(practice)}label:{Text("تحقق من حلي").primaryButton()}.disabled(Question.parse(input)==nil)
                                    Button("لم أعرف الحل"){store.add(Attempt(date:Date(),question:practice,input:"لم أعرف الحل",correct:false,seconds:Date().timeIntervalSince(practiceStarted)));load(practice,answer:"لم أعرف الحل")}.frame(maxWidth:.infinity)
                                }else if practiceResult==true{
                                    Label("رائع! إجابتك صحيحة",systemImage:"checkmark.circle.fill").foregroundStyle(.green).font(.headline)
                                    Button{beginPractice(from:practice)}label:{Text("مسألة جديدة").primaryButton()}
                                }else{
                                    Text(NotebookPlan.diagnosis(practice,input)).foregroundStyle(.orange)
                                    Button{load(practice,answer:input)}label:{Label("حل محاولتي خطوة بخطوة",systemImage:"book.pages").primaryButton()}
                                    Button("أحاول مرة أخرى"){input="";practiceResult=nil;practiceStarted=Date()}
                                }
                            }.panel()
                        }
                        if practice==nil{
                            DisclosureGroup("إعدادات طريقة الشرح"){
                                VStack(alignment:.leading,spacing:12){
                                    Picker("التفصيل",selection:$detail){ForEach(NotebookDetail.allCases){Text($0.rawValue).tag($0)}}
                                    HStack{Text("سرعة الكتابة");Spacer();Text("\(speed,specifier:"%.1f")×")}
                                    Slider(value:$speed,in:0.5...2,step:0.25)
                                    Toggle("اختبرني قبل كشف حلّ كل خطوة",isOn:$checkMode)
                                    Picker("صوت المعلم",selection:$voice){
                                        Text("أفضل صوت متاح").tag("")
                                        ForEach(TutorSpeech.arabicVoices,id:\.identifier){v in Text(TutorSpeech.label(v)).tag(v.identifier)}
                                        if !voice.isEmpty && !TutorSpeech.arabicVoices.contains(where:{$0.identifier==voice}){Text("الصوت السابق غير متاح").tag(voice)}
                                    }
                                    HStack{Text("سرعة الصوت");Spacer();Text("\(voiceRate,specifier:"%.2f")×")}
                                    Slider(value:$voiceRate,in:0.55...1.5,step:0.05)
                                }.padding(.top,12)
                            }.panel()
                        }
                    }
                    .padding(geometry.size.width<360 ? 10:16)
                    .frame(width:min(geometry.size.width,820),alignment:.center)
                    .frame(width:geometry.size.width,alignment:.center)
                }
                .scrollBounceBehavior(.basedOnSize)
                .frame(width:geometry.size.width)
                .accessibilityIdentifier("notebook.scroll")
                if practice==nil{
                    VStack(spacing:7){
                        ProgressView(value:Double(index+1),total:Double(plan.steps.count)).tint(notebookPurple)
                        HStack(spacing:8){
                            Button{go(max(0,index-1))}label:{Label("السابق",systemImage:"backward.end.fill").font(.caption.bold()).frame(minHeight:44)}
                                .disabled(index==0).accessibilityIdentifier("notebook.previous")
                            Spacer(minLength:2)
                            Button{
                                if complete{restart()}
                                else if playing{playing=false;speaker.pause()}
                                else {
                                    playing=true
                                    if speechEnabled{if speaker.paused{speaker.resume()}else if !speaker.busy && elapsed < duration+hold{speak()}}
                                }
                            }label:{Image(systemName:complete ? "arrow.clockwise":playing ? "pause.fill":"play.fill").font(.title2).frame(width:46,height:46).foregroundStyle(.white).background(notebookPurple,in:Circle())}
                                .accessibilityLabel(playing ? "إيقاف مؤقت":"تشغيل").accessibilityIdentifier("notebook.play")
                            Spacer(minLength:2)
                            Button{go(min(plan.steps.count-1,index+1))}label:{Label("التالي",systemImage:"forward.end.fill").font(.caption.bold()).frame(minHeight:44)}
                                .disabled(finalStep || !canAdvance).accessibilityIdentifier("notebook.next")
                        }
                    }.padding(.horizontal,16).padding(.vertical,6).background(.regularMaterial)
                }
            }.frame(width:geometry.size.width,height:geometry.size.height)
        }.background(StudyTheme.canvas)
        .environment(\.layoutDirection,.rightToLeft)
        .onAppear{if speechEnabled{speak()}}
        .onReceive(ticker){_ in
            guard playing,practice==nil else{return}
            elapsed+=0.10*speed
            if writingComplete && speechComplete {
                if awaiting{playing=false}
                else if elapsed>=duration+hold && canAdvance{ if finalStep{playing=false}else{go(index+1)} }
            }
        }
        .onChange(of:checkMode){_ in go(index)}
        .onChange(of:voiceRate){_ in if playing && speechEnabled{speak()}}
        .onChange(of:voice){_ in if playing && speechEnabled{speak()}}
        .onChange(of:speechEnabled){value in if value && playing{speak()}else if !value{speaker.stop()}}
        .onDisappear{speaker.stop()}
    }
    func gradeStep(_ expected:String){
        guard !checked else{return}
        focused=false
        let right=Question.parse(verifyInput).flatMap{actual in Question.parse(expected).map{abs(actual-$0)<0.000001}} ?? false
        if right{
            checked=true;answeredCorrectly=true;verifiedSteps.insert(index);verifyMessage="ممتاز! هذه خطوة صحيحة."
            playing=true;elapsed=0;if speechEnabled{speak()}
        }else{
            if firstMissed==nil{firstMissed=frame.title}
            answeredCorrectly=false;verifyMessage="راجع الأرقام الملوّنة وجرّب مرة أخرى. لا بأس، نحن نتعلم!"
            playing=false;speaker.stop()
        }
    }
    func revealStep(_ expected:String){
        guard !checked else{return}
        if firstMissed==nil{firstMissed=frame.title}
        checked=true;answeredCorrectly=false;verifyMessage="الحل: \(expected). راجع طريقة الحساب ثم جرّب المثال التالي."
        focused=false;playing=true;elapsed=0;if speechEnabled{speak()}
    }
    func go(_ next:Int){
        guard plan.steps.indices.contains(next) else{return}
        speaker.stop();index=next;elapsed=0;verifyInput="";verifyMessage="";checked=false;answeredCorrectly=false;playing=true;focused=false
        if speechEnabled{speak()}
    }
    func restart(){practice=nil;firstMissed=nil;verifiedSteps=[];go(0)}
    func load(_ next:Question,answer:String){
        speaker.stop();plan=NotebookPlan.make(next);diagnosis=NotebookPlan.diagnosis(next,answer)
        practice=nil;practiceResult=nil;input="";checkMode=true;restart()
    }
    func beginPractice(from source:Question?=nil){
        speaker.stop();playing=false;practice=NotebookPlan.similar(to:source ?? plan.question);input="";practiceResult=nil;practiceStarted=Date()
    }
    func gradePractice(_ q:Question){
        guard practiceResult==nil else{return}
        focused=false;let right=q.accepts(input);practiceResult=right
        store.add(Attempt(date:Date(),question:q,input:input,correct:right,seconds:Date().timeIntervalSince(practiceStarted)))
    }
    func speak(){guard speechEnabled else{return};speaker.speak(narration,voice:voice,rate:voiceRate)}
}

// A single, non-scrolling drawing surface. Coordinates are always left-to-right.
// The surrounding Arabic page remains RTL; the page's vertical scroll owns gestures.
struct NotebookPaper:View {
    let frame:NotebookStep
    let changed:[NotebookCell]
    let revealCount:Int
    var showsPen:Bool = false
    private let cellHeight:CGFloat=35
    private var columns:Int{max(1,frame.grid.map(\.count).max() ?? 1)}
    private var rows:Int{max(1,frame.grid.count)}
    private var boardHeight:CGFloat{max(120,CGFloat(rows)*cellHeight+28)}
    private var visibleCells:[NotebookCell:String]{
        var result:[NotebookCell:String]=[:],left=revealCount
        for cell in changed {
            guard frame.grid.indices.contains(cell.row),frame.grid[cell.row].indices.contains(cell.column) else{continue}
            let value=frame.grid[cell.row][cell.column],n=min(left,value.count)
            result[cell]=String(value.prefix(n));left=max(0,left-n)
        }
        return result
    }
    private func displayed(_ row:Int,_ col:Int)->String{
        visibleCells[NotebookCell(row:row,column:col)] ?? frame.grid[row][col]
    }
    var body:some View {
        Group {
            if columns==1 {
                VStack(alignment:.center,spacing:16){
                    ForEach(frame.grid.indices,id:\.self){r in
                        Text(frame.grid[r].isEmpty ? "":displayed(r,0))
                            .font(.system(size:r==0 ? 25:18,weight:.medium,design:.rounded))
                            .minimumScaleFactor(0.6).fixedSize(horizontal:false,vertical:true)
                            .foregroundStyle(notebookInk).multilineTextAlignment(.center)
                            .frame(maxWidth:.infinity)
                    }
                }.padding(18).frame(maxWidth:.infinity,minHeight:180)
                    .background { paper.clipShape(RoundedRectangle(cornerRadius:14)) }
            } else {
                Canvas { context,size in
                    let fit=NotebookLayout(width:Double(size.width),columns:columns,rows:rows)
                    let cw=CGFloat(fit.cellWidth)
                    let left=CGFloat(fit.originX)
                    func point(_ cell:NotebookCell)->CGPoint {
                        CGPoint(x:left+CGFloat(cell.column)*cw+cw/2,y:14+CGFloat(cell.row)*cellHeight+cellHeight/2)
                    }
                    // Draw backgrounds and arrows before the characters, with deterministic
                    // physical coordinates unaffected by the surrounding interface direction.
                    for cell in frame.highlights {
                        let p=point(cell)
                        let rect=CGRect(x:p.x-cw/2+1,y:p.y-cellHeight/2+2,width:max(1,cw-2),height:cellHeight-4)
                        context.fill(Path(roundedRect:rect,cornerRadius:7),with:.color(cell.row==0 ? Color.orange.opacity(0.35) : Color(red:0.82,green:0.88,blue:1)))
                    }
                    for arrow in frame.arrows {
                        let a=point(arrow.from),b=point(arrow.to)
                        guard a != b else{continue}
                        let direction:CGFloat=b.x>=a.x ? -1:1
                        let inset=min(10,cw*0.28)
                        let start=CGPoint(x:a.x+direction*inset,y:a.y)
                        let end=CGPoint(x:b.x+direction*inset,y:b.y)
                        let curve=CGPoint(x:max(4,min(size.width-4,(start.x+end.x)/2+direction*min(19,cw*0.5))),y:(a.y+b.y)/2)
                        var p=Path();p.move(to:start);p.addQuadCurve(to:end,control:curve)
                        let angle=atan2(end.y-curve.y,end.x-curve.x)
                        let head:CGFloat=6
                        p.move(to:CGPoint(x:end.x-head*cos(angle-0.55),y:end.y-head*sin(angle-0.55)))
                        p.addLine(to:end)
                        p.addLine(to:CGPoint(x:end.x-head*cos(angle+0.55),y:end.y-head*sin(angle+0.55)))
                        context.stroke(p,with:.color(notebookPurple.opacity(0.85)),style:StrokeStyle(lineWidth:1.5,lineCap:.round,lineJoin:.round))
                    }
                    let visible=visibleCells
                    for r in frame.grid.indices {
                        for col in frame.grid[r].indices {
                            let cell=NotebookCell(row:r,column:col),v=visible[cell] ?? frame.grid[r][col]
                            guard !v.isEmpty else{continue}
                            let p=point(cell)
                            let fontSize=min(v.count>1 ? 18.0:27.0,cw*(v.count>1 ? 0.65:0.82))
                            let rendered=Text(v)
                                .font(.system(size:fontSize,weight:.semibold,design:.monospaced))
                                .foregroundColor(frame.highlights.contains(cell) ? (cell.row==0 ? .orange:notebookPurple):notebookInk)
                            context.draw(rendered,at:p,anchor:.center)
                        }
                    }
                    if showsPen,revealCount < changed.reduce(0,{$0+frame.grid[$1.row][$1.column].count}) {
                        var remaining=revealCount
                        if let active=changed.first(where:{cell in
                            let count=frame.grid[cell.row][cell.column].count
                            if remaining<count{return true};remaining-=count;return false
                        }){
                            let p=point(active)
                            context.draw(Text("✎").font(.system(size:max(12,min(22,cw*0.9)),weight:.bold)).foregroundColor(.orange),at:CGPoint(x:max(10,min(size.width-12,p.x+cw*0.35)),y:max(10,p.y-10)),anchor:.center)
                        }
                    }
                }
                .frame(maxWidth:.infinity)
                .frame(height:boardHeight)
                .background { paper }
                .clipShape(RoundedRectangle(cornerRadius:14))
                .accessibilityLabel("صفحة الدفتر: "+frame.title+". "+frame.detail)
            }
        }
        .frame(maxWidth:.infinity,alignment:.center)
        .environment(\.layoutDirection,.leftToRight)
    }
    private var paper:some View {
        ZStack{
            Color(red:1,green:0.985,blue:0.94)
            Canvas{context,size in
                var p=Path()
                for y in stride(from:CGFloat(14)+cellHeight,to:size.height,by:cellHeight){
                    p.move(to:CGPoint(x:0,y:y));p.addLine(to:CGPoint(x:size.width,y:y))
                }
                context.stroke(p,with:.color(Color(red:0.80,green:0.86,blue:0.92)),lineWidth:1)
                var margin=Path();margin.move(to:CGPoint(x:size.width-10,y:0));margin.addLine(to:CGPoint(x:size.width-10,y:size.height))
                context.stroke(margin,with:.color(.red.opacity(0.35)),lineWidth:1)
            }
        }
    }
}
