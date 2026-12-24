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
                        }label:{Text("اشرح مسألتي").primaryButton()}
                        if !status.isEmpty{Text(status).font(.caption).foregroundStyle(.red)}
                    }.panel()
                }
                Button{
                    sample=example();choose=true
                }label:{Label("مثال تدريبي جاهز",systemImage:"play.circle").primaryButton()}
            }.padding(18)
        }.navigationTitle("الشرح").background(Color(uiColor:.systemGroupedBackground))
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
    let question:Question
    let wrongAnswer:String?
    let onClose:()->Void
    @State private var plan:NotebookPlan
    @State private var diagnosis:String?
    @State private var index=0
    @State private var elapsed:Double=0
    @State private var playing=true
    @State private var detail:NotebookDetail = .detailed
    @State private var speed=1.0
    @State private var speechEnabled=false
    @State private var speaker=AVSpeechSynthesizer()
    @State private var practice:Question?
    @State private var input=""
    @State private var practiceResult:Bool?
    @State private var practiceStarted=Date()
    @State private var verifyInput=""
    @State private var verifyMessage=""
    @State private var checkMode=false
    @State private var checked=false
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
        for r in frame.grid.indices{
            for col in frame.grid[r].indices.reversed(){
                let old=previous.flatMap{p in p.indices.contains(r) && p[r].indices.contains(col) ? p[r][col]:nil}
                if !frame.grid[r][col].isEmpty && frame.grid[r][col] != old{cells.append(NotebookCell(row:r,column:col))}
            }
        }
        return cells
    }
    private var charCount:Int {changed.reduce(0){$0+frame.grid[$1.row][$1.column].count}}
    private var duration:Double {Double(charCount)*detail.secondsPerCharacter}
    private var hold:Double {max(detail.minimumHold,Double(frame.detail.count)/(detail == .detailed ? 11:detail == .normal ? 17:28))}
    private var revealCharacters:Int {min(charCount,Int(elapsed/detail.secondsPerCharacter))}
    private var finalStep:Bool {index+1==plan.steps.count}
    private var complete:Bool {finalStep && revealCharacters>=charCount}
    var body:some View{
        VStack(spacing:0){
            HStack{
                VStack(alignment:.leading,spacing:3){Text("الدفتر الذكي").font(.headline.bold());Text(plan.question.topic.name).font(.caption).foregroundStyle(.secondary)}
                Spacer()
                Button{speechEnabled.toggle();if speechEnabled{speak()}else{speaker.stopSpeaking(at:.immediate)}}label:{Image(systemName:speechEnabled ? "speaker.wave.2.fill":"speaker.slash").font(.title2)}.accessibilityLabel("قراءة الشرح")
                Button(action:onClose){Image(systemName:"xmark.circle.fill").font(.title2)}.accessibilityLabel("إغلاق")
            }.padding(14)
            Divider()
            ScrollView{
                VStack(alignment:.leading,spacing:14){
                    if let diagnosis{
                        DisclosureGroup {
                            Text(diagnosis).font(.subheadline).padding(.top,7)
                        } label:{
                            VStack(alignment:.leading,spacing:3){
                                Label("تحليل الإجابة",systemImage:"magnifyingglass").font(.headline).foregroundStyle(.orange)
                                Text("إجابتك تختلف عن الناتج الصحيح؛ اضغط للتفاصيل.").font(.caption).foregroundStyle(.secondary)
                            }
                        }.panel()
                    }
                    Text(plan.question.prompt).font(.system(.title2,design:.monospaced).bold()).frame(maxWidth:.infinity,alignment:.center).environment(\.layoutDirection,.leftToRight)
                    if practice==nil{
                        NotebookPaper(frame:frame,changed:changed,revealCount:revealCharacters)
                        VStack(alignment:.leading,spacing:7){
                            Text("الخطوة \(index+1) من \(plan.steps.count)").font(.caption).foregroundStyle(notebookPurple)
                            Text(frame.title).font(.title3.bold())
                            Text(frame.detail).font(.body)
                        }.panel()
                        if checkMode,let prompt=frame.checkPrompt,let expected=frame.checkAnswer{
                            VStack(alignment:.leading,spacing:8){
                                Text(prompt).font(.headline)
                                TextField("إجابتك عن هذه الخطوة",text:$verifyInput).keyboardType(.numbersAndPunctuation).textFieldStyle(.roundedBorder).focused($focused)
                                Button("تحقق"){
                                    focused=false
                                    if let actual=Question.parse(verifyInput),let correct=Question.parse(expected),abs(actual-correct)<0.000001{checked=true;verifyMessage="ممتاز! هذه الخطوة صحيحة."}
                                    else{checked=false;verifyMessage="راجع الأرقام الملوّنة. الصحيح \(expected). "+frame.detail}
                                }.buttonStyle(.borderedProminent)
                                if !verifyMessage.isEmpty{Text(verifyMessage).font(.subheadline).foregroundStyle(checked ? .green:.orange)}
                            }.panel()
                        }
                        if complete{
                            VStack(alignment:.leading,spacing:10){
                                Label("ملخص طريقة الحل",systemImage:"checkmark.seal.fill").font(.headline).foregroundStyle(.green)
                                Text(plan.summary)
                                Button{beginPractice()}label:{Label("طبق بنفسك بأرقام جديدة",systemImage:"pencil.and.list.clipboard").primaryButton()}
                                Button{restart()}label:{Label("أعد الشرح",systemImage:"arrow.clockwise").frame(maxWidth:.infinity)}
                            }.panel()
                        }
                    }else if let practice{
                        VStack(alignment:.leading,spacing:12){
                            Text("دورك الآن").font(.title3.bold())
                            Text(practice.prompt+" = ؟").font(.system(size:32,weight:.bold,design:.rounded)).minimumScaleFactor(0.5).frame(maxWidth:.infinity).environment(\.layoutDirection,.leftToRight)
                            TextField("اكتب إجابتك",text:$input).keyboardType(.numbersAndPunctuation).textFieldStyle(.roundedBorder).focused($focused).disabled(practiceResult != nil)
                            if practiceResult==nil{
                                Button{gradePractice(practice)}label:{Text("تحقق من حلي").primaryButton()}.disabled(Question.parse(input)==nil)
                                Button("لم أعرف الحل"){store.add(Attempt(date:Date(),question:practice,input:"لم أعرف الحل",correct:false,seconds:Date().timeIntervalSince(practiceStarted)));load(practice,answer:"لم أعرف الحل")}.frame(maxWidth:.infinity)
                            }else if practiceResult==true{
                                Label("إجابة صحيحة، رائع!",systemImage:"checkmark.circle.fill").foregroundStyle(.green).font(.headline)
                                Button{beginPractice(from:practice)}label:{Text("مسألة جديدة").primaryButton()}
                            }else{
                                Text(NotebookPlan.diagnosis(practice,input)).foregroundStyle(.orange)
                                Button{load(practice,answer:input)}label:{Label("حل محاولتي خطوة بخطوة",systemImage:"book.pages").primaryButton()}
                                Button("أحاول مرة أخرى"){input="";practiceResult=nil;practiceStarted=Date()}
                            }
                        }.panel()
                    }
                    if practice==nil{
                        DisclosureGroup("إعدادات الشرح"){
                            VStack(alignment:.leading,spacing:12){
                                Picker("التفصيل",selection:$detail){ForEach(NotebookDetail.allCases){Text($0.rawValue).tag($0)}}.pickerStyle(.segmented)
                                HStack{Text("سرعة الكتابة");Spacer();Text("\(speed,specifier:"%.1f")×")}
                                Slider(value:$speed,in:0.5...2,step:0.25)
                                Toggle("اختبرني في كل خطوة",isOn:$checkMode).onChange(of:checkMode){enabled in if enabled{playing=false}}
                            }.padding(.top,12)
                        }.panel()
                    }
                }.padding(14)
            }
            if practice==nil{
                VStack(spacing:7){
                    ProgressView(value:Double(index+1),total:Double(plan.steps.count)).tint(notebookPurple)
                    HStack(spacing:14){
                        Button{go(max(0,index-1),manual:true)}label:{Label("السابق",systemImage:"backward.end.fill").font(.caption.bold())}.disabled(index==0)
                        Spacer()
                        Button{
                            if complete{restart()}
                            else{playing.toggle();if !playing{speaker.pauseSpeaking(at:.immediate)}else if speechEnabled{speak()}}
                        }label:{Image(systemName:complete ? "arrow.clockwise":playing ? "pause.fill":"play.fill").font(.title2).frame(width:46,height:46).foregroundStyle(.white).background(notebookPurple,in:Circle())}.accessibilityLabel(playing ? "إيقاف مؤقت":"تشغيل")
                        Spacer()
                        Button{go(min(plan.steps.count-1,index+1),manual:true)}label:{Label("التالي",systemImage:"forward.end.fill").font(.caption.bold())}
                            .disabled(finalStep || (checkMode && frame.checkAnswer != nil && !checked))
                    }
                }.padding(.horizontal,16).padding(.vertical,8).background(.regularMaterial)
            }
        }.background(Color(uiColor:.systemGroupedBackground))
        .environment(\.layoutDirection,.rightToLeft)
        .onReceive(ticker){_ in
            guard playing,practice==nil else{return}
            elapsed+=0.10*speed
            if elapsed>=duration+hold{
                if finalStep{playing=false}
                else if checkMode && frame.checkAnswer != nil && !checked{playing=false}
                else{go(index+1)}
            }
        }
        .onDisappear{speaker.stopSpeaking(at:.immediate)}
    }
    func go(_ next:Int,manual:Bool=false){
        guard plan.steps.indices.contains(next) else{return}
        index=next;elapsed=0;verifyInput="";verifyMessage="";checked=false
        if manual && !playing { elapsed=duration }
        if speechEnabled{speak()}
    }
    func restart(){go(0);playing=true;practice=nil}
    func load(_ next:Question,answer:String){
        speaker.stopSpeaking(at:.immediate)
        plan=NotebookPlan.make(next);diagnosis=NotebookPlan.diagnosis(next,answer)
        practice=nil;practiceResult=nil;input="";restart()
    }
    func beginPractice(from source:Question?=nil){
        speaker.stopSpeaking(at:.immediate);playing=false
        practice=NotebookPlan.similar(to:source ?? plan.question);input="";practiceResult=nil;practiceStarted=Date()
    }
    func gradePractice(_ q:Question){
        guard practiceResult==nil else{return}
        focused=false
        let right=q.accepts(input);practiceResult=right
        store.add(Attempt(date:Date(),question:q,input:input,correct:right,seconds:Date().timeIntervalSince(practiceStarted)))
    }
    func speak(){
        guard speechEnabled else{return}
        speaker.stopSpeaking(at:.immediate)
        let u=AVSpeechUtterance(string:frame.title+". "+frame.detail)
        u.voice=AVSpeechSynthesisVoice(language:"ar-SA")
        u.rate=detail == .detailed ? 0.40:0.48
        speaker.speak(u)
    }
}

// A single, non-scrolling drawing surface. Coordinates are always left-to-right.
// The surrounding Arabic page remains RTL; the page's vertical scroll owns gestures.
struct NotebookPaper:View {
    let frame:NotebookStep
    let changed:[NotebookCell]
    let revealCount:Int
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
                            .font(.system(size:r==0 ? 27:19,weight:.medium,design:.serif))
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
                        context.fill(Path(roundedRect:rect,cornerRadius:7),with:.color(Color(red:0.82,green:0.88,blue:1)))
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
                                .foregroundColor(frame.highlights.contains(cell) ? notebookPurple:notebookInk)
                            context.draw(rendered,at:p,anchor:.center)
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
