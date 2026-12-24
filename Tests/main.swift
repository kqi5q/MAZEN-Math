import Foundation
var checks=0
func check(_ condition:@autoclosure()->Bool,_ message:String="",file:String=#file,line:Int=#line){
    precondition(condition(),"Check \(checks) failed: \(message) at \(file):\(line)");checks+=1
}
func calc(_ text:String)->Double?{var parser=ArithmeticParser(text);return parser.run()}
func close(_ a:Double?,_ b:Double)->Bool{guard let a else{return false};return abs(a-b)<0.000001}
for a in 1...50 {
    for b in 1...50 {
        check(Practice.make(.multiply,a,b).answer==Double(a*b))
        check(Practice.make(.divide,a,b).answer==Double(b))
        check(Practice.make(.add,a,b).answer==Double(a+b))
        check(Practice.make(.subtract,a,b).answer==Double(b))
        check(Practice.make(.multiply,a,b,reverse:true).answer==Double(b))
        check(Practice.make(.powers,a,b).answer==Double(a*a))
        check(Practice.make(.roots,a,b).answer==Double(a))
        check(Practice.make(.equations,a,b).answer==Double(b))
        check(Practice.make(.ratios,a,b).answer==Double(b*2))
    }
}
for a in 1...12 {
    for topic in [Topic.multiply,.divide,.add,.subtract]{
        let quiz=Practice.quiz(topic:topic,table:a,difficulty:1,count:12)
        check(quiz.count==12);check(Set(quiz.map(\.id)).count==12)
    }
}
check(Practice.quiz(topic:nil,table:nil,difficulty:1,count:0).isEmpty)
check(Practice.quiz(topic:nil,table:nil,difficulty:1,count:300).count==100)
check(Practice.make(.multiply,7,8).accepts("٥٦"))
check(Practice.make(.multiply,7,8).accepts("56"))
check(!Practice.make(.multiply,7,8).accepts("55"))
check(Question.parse("١ / ٢")==0.5)
check(Question.parse("٠٫٥")==0.5)
check(Question.parse("۱٬۲۳۴")==1234)
check(Question.parse("−٤")==(-4))
check(Question.parse("1/0")==nil)
check(Question.parse("NaN")==nil && Question.parse("inf")==nil)
check(Question.format(1.00000001)=="1")
for t in Topic.allCases{
    for q in Practice.lesson(t,table:1){
        check(q.answer.isFinite);check(q.accepts(q.displayAnswer));check(Set(q.options).count==4);check(q.options.contains(q.displayAnswer))
    }
}
for (text,answer) in [("8×7",56.0),("٦÷٢",3),("2+3×4",14),("(2+3)×4",20),("2^3^2",512),("-2^2",-4),("(-2)^2",4),("√81",9),("25%×80",20),("١٫٥+٢٫٥",4),("8/4/2",1)]{
    check(close(calc(text),answer),text)
}
for text in ["1/0","2+","(3","√(-1)","2^^3","1..2","",String(repeating:"(",count:300)]{check(calc(text)==nil,text)}
print("Passed \(checks) arithmetic and parser checks")

func rowNumber(_ row:[String])->Int?{
    let s=row.filter{$0=="−" || (!$0.isEmpty && $0.allSatisfy(\.isNumber))}.joined().replacingOccurrences(of:"−",with:"-")
    return Int(s)
}
func expectedAdd(_ a:Int,_ b:Int)->[Int]{
    var a=a,b=b,carry=0,results:[Int]=[]
    repeat{let t=a%10+b%10+carry;results.append(t);carry=t/10;a/=10;b/=10}while a>0 || b>0 || carry>0
    return results
}
func expectedSubtract(_ a:Int,_ b:Int)->[Int]{
    var x=max(a,b),y=min(a,b),borrow=0,results:[Int]=[]
    repeat{var d=x%10-borrow-y%10;borrow=d<0 ? 1:0;if d<0{d+=10};results.append(d);x/=10;y/=10}while x>0 || y>0
    return results
}
func expectedDivide(_ a:Int,_ b:Int)->[Int]{
    var r=0,results:[Int]=[]
    for ch in String(a){let d=Int(String(ch))!,n=r*10+d,q=n/b;r=n-q*b;results += [n,q,r]}
    return results
}
let examples=[(53,62),(22,24),(502,178),(1000,999),(12,7),(0,5),(0,0),(5,0),(4,9),(999999,999999),(999999,123456),(100000,1),(100020,989),(99999,999998)]
for topic in [Topic.add,.subtract,.multiply,.divide,.mental]{
    for (a,b) in examples{
        if topic == .divide && b==0{check(NotebookPlan.custom(topic,a,b)==nil);continue}
        guard let q=NotebookPlan.custom(topic,a,b) else{preconditionFailure("Missing question")}
        let p=NotebookPlan.make(q)
        check(p.steps.count>2);check(p.summary.count>10)
        for step in p.steps{
            for cell in step.highlights{
                check(step.grid.indices.contains(cell.row));check(step.grid[cell.row].indices.contains(cell.column))
            }
            for arrow in step.arrows{
                for cell in [arrow.from,arrow.to]{check(step.grid.indices.contains(cell.row));check(step.grid[cell.row].indices.contains(cell.column))}
            }
            if step.needsVerification{check(Question.parse(step.checkAnswer ?? "") != nil);check(!(step.checkPrompt ?? "").isEmpty)}
        }
        let answers=p.steps.compactMap{$0.checkAnswer}.compactMap{Int($0)}
        let last=p.steps.last!
        switch topic{
        case .add,.mental:
            check(answers==expectedAdd(a,b),"add sequence \(a),\(b)")
            check(rowNumber(last.grid.last!)==a+b,"add grid")
        case .subtract:
            check(answers==expectedSubtract(a,b),"subtract sequence \(a),\(b)")
            check(rowNumber(last.grid.last!)==a-b,"subtract grid")
        case .multiply:
            check(rowNumber(last.grid.last!)==a*b,"multiply grid \(a),\(b)")
            let actual=p.steps.filter{$0.title.hasPrefix("اضرب")}.compactMap{$0.checkAnswer}.compactMap(Int.init)
            var expected:[Int]=[]
            for bc in String(b).reversed(){
                let d=Int(String(bc))!;var carry=0
                for ac in String(a).reversed(){let n=Int(String(ac))!*d+carry;expected.append(n);carry=n/10}
            }
            check(actual==expected,"multiplication step products")
        case .divide:
            check(answers==expectedDivide(a,b),"long division steps \(a),\(b)")
            check(rowNumber(last.grid[0])==a/b,"quotient");check(rowNumber(last.grid[last.grid.count-2])==a%b,"remainder grid \(a),\(b)")
        default:break
        }
        check(NotebookPlan.similar(to:q).id != q.id)
    }
}
for t in Topic.allCases{
    for q in Practice.lesson(t,table:7){
        let p=NotebookPlan.make(q)
        check(!p.steps.isEmpty);check(p.steps.contains(where:{$0.needsVerification}))
        check(p.steps.last!.detail.contains(q.displayAnswer) || t == .divide)
    }
}
check(NotebookPlan.diagnosis(NotebookPlan.custom(.multiply,53,62)!,"424").contains("لا يمكن"))
check(NotebookPlan.diagnosis(NotebookPlan.custom(.add,29,38)!,"57").contains("لا يمكن"))
check(!NotebookProgress.canAdvance(writingComplete:true,speechComplete:false,requiresAnswer:false,answered:false))
check(!NotebookProgress.canAdvance(writingComplete:false,speechComplete:true,requiresAnswer:false,answered:true))
check(!NotebookProgress.canAdvance(writingComplete:true,speechComplete:true,requiresAnswer:true,answered:false))
check(NotebookProgress.canAdvance(writingComplete:true,speechComplete:true,requiresAnswer:true,answered:true))
check(MathSpokenText.make("7 × 8 = 56").contains("ضرب"))
check(MathSpokenText.make("٤ ÷ ٢").contains("قسمة"))
check(MathSpokenText.make("50% × 80").contains("بالمئة"))
for width in [200.0,240,280,320,375,393,430,600,820,1024,1366]{
    for columns in 1...30{
        let layout=NotebookLayout(width:width,columns:columns,rows:25)
        check(layout.cellWidth>0);check(layout.originX>=0)
        check(layout.originX+layout.totalWidth<=width+0.0001)
        check(abs(layout.originX-(width-layout.originX-layout.totalWidth))<0.0001)
    }
}
let sample=Practice.make(.multiply,7,8)
var record=Record(attempts:[Attempt(date:Date(),question:sample,input:"56",correct:true,seconds:3)])
check(record.isValid)
let restored=try JSONDecoder().decode(Record.self,from:JSONEncoder().encode(record))
check(restored.isValid && restored.attempts.count==1 && restored.attempts[0].correct)
record.mistakes=[Mistake(question:sample,failures:-1)]
check(!record.isValid)
print("Passed \(checks) total arithmetic, step, geometry, voice text and backup checks")
