import Foundation

struct NotebookCell: Hashable {
    let row:Int
    let column:Int
}
struct NotebookArrow: Hashable {
    let from:NotebookCell
    let to:NotebookCell
}
struct NotebookStep {
    let grid:[[String]]
    let highlights:Set<NotebookCell>
    let arrows:[NotebookArrow]
    let title:String
    let detail:String
    var checkPrompt:String? = nil
    var checkAnswer:String? = nil
}
struct NotebookPlan {
    let question:Question
    let steps:[NotebookStep]
    let summary:String
    static let places=["الآحاد","العشرات","المئات","الآلاف","عشرات الآلاف","مئات الآلاف","الملايين","عشرات الملايين","مئات الملايين","المليارات","عشرات المليارات","مئات المليارات"]
    static func place(_ i:Int)->String { i<places.count ? places[i] : "المنزلة \(i+1)" }
    static func digits(_ n:Int)->[Int]{String(n).reversed().compactMap{Int(String($0))}}
    static func integerPair(_ q:Question)->(Int,Int)? {
        guard !q.prompt.contains("?"), !q.prompt.contains("."), !q.prompt.contains("%"), !q.prompt.contains("=") else{return nil}
        let parts=q.prompt.components(separatedBy:CharacterSet(charactersIn:"×÷+−-")).map{$0.trimmingCharacters(in:.whitespaces)}
        guard parts.count==2,let a=Int(parts[0]),let b=Int(parts[1]),a>=0,b>=0,a<=999999,b<=999999 else{return nil}
        return(a,b)
    }
    static func custom(_ t:Topic,_ a:Int,_ b:Int)->Question? {
        guard a>=0,b>=0,a<=999999,b<=999999 else{return nil}
        switch t{
        case .multiply:return Question(topic:t,prompt:"\(a) × \(b)",answer:Double(a*b),explanation:"نضرب الرقمين باستخدام المنازل.")
        case .add,.mental:return Question(topic:t,prompt:"\(a) + \(b)",answer:Double(a+b),explanation:"نجمع المنازل من اليمين.")
        case .subtract:return Question(topic:t,prompt:"\(a) − \(b)",answer:Double(a-b),explanation:"نطرح المنازل مع الاستلاف عند الحاجة.")
        case .divide:guard b != 0 else{return nil};return Question(topic:t,prompt:"\(a) ÷ \(b)",answer:Double(a)/Double(b),explanation:"نقسم من اليسار وننزّل الأرقام بالتتابع.")
        default:return nil
        }
    }
    static func make(_ q:Question)->NotebookPlan {
        if let (a,b)=integerPair(q){
            switch q.topic {
            case .multiply:return multiply(q,a,b)
            case .add,.mental:return add(q,a,b)
            case .subtract:return subtract(q,a,b)
            case .divide: if b != 0{return divide(q,a,b)}
            default:break
            }
        }
        return conceptual(q)
    }
    private static func ready(_ rows:Int,_ cols:Int)->[[String]]{Array(repeating:Array(repeating:"",count:cols),count:rows)}
    private static func write(_ value:Int,_ row:Int,_ last:Int,_ grid:inout [[String]]){
        for (i,c) in String(value).reversed().enumerated() where last-i>=0 {grid[row][last-i]=String(c)}
    }
    private static func bar(_ row:Int,_ grid:inout [[String]]){for i in grid[row].indices{grid[row][i]="—"}}
    private static func step(_ grid:[[String]],_ title:String,_ detail:String,_ cells:[NotebookCell]=[],_ arrows:[NotebookArrow]=[],_ prompt:String?=nil,_ answer:String?=nil)->NotebookStep{
        NotebookStep(grid:grid,highlights:Set(cells),arrows:arrows,title:title,detail:detail,checkPrompt:prompt,checkAnswer:answer)
    }
    private static func c(_ row:Int,_ col:Int)->NotebookCell{NotebookCell(row:row,column:col)}

    static func add(_ q:Question,_ a:Int,_ b:Int)->NotebookPlan{
        let ad=digits(a),bd=digits(b),n=max(ad.count,bd.count),w=n+2,last=w-1
        var grid=ready(5,w),steps:[NotebookStep]=[]
        write(a,1,last,&grid);write(b,2,last,&grid);grid[2][0]="+";bar(3,&grid)
        steps.append(step(grid,"رتّب المنازل","نضع الآحاد تحت الآحاد والعشرات تحت العشرات، ثم نبدأ من اليمين."))
        var carry=0
        for i in 0...n{
            let x=i<ad.count ? ad[i]:0,y=i<bd.count ? bd[i]:0,col=last-i
            if i==n && carry==0{break}
            let total=x+y+carry,oldCarry=carry
            let from=[c(1,col),c(2,col)]
            steps.append(step(grid,"اجمع "+place(i),"نجمع \(x) + \(y)"+(oldCarry>0 ? " + \(oldCarry) المحمول":"")+" = \(total).",from,from.map{NotebookArrow(from:$0,to:c(4,col))},"كم مجموع هذه المنزلة؟",String(total)))
            grid[4][col]=String(total%10);carry=total/10
            var marks=[c(4,col)]
            if carry>0 && col>0{grid[0][col-1]=String(carry);marks.append(c(0,col-1))}
            steps.append(step(grid,"اكتب الناتج",carry>0 ? "نكتب \(total%10) في "+place(i)+"، ونحمل \(carry) إلى المنزلة التالية لأن كل عشرة تكوّن وحدة أعلى." : "نكتب \(total%10) في خانة "+place(i)+". لا يوجد حمل.",marks,[NotebookArrow(from:c(2,col),to:c(4,col))]))
        }
        steps.append(step(grid,"تحقق من الناتج","نجمع جميع المنازل ونقرأ الناتج النهائي من اليسار إلى اليمين: \(q.displayAnswer)."))
        return .init(question:q,steps:steps,summary:"رتّب المنازل، اجمع من اليمين، احمل العشرات عند الحاجة، ثم اقرأ الناتج.")
    }

    static func subtract(_ q:Question,_ a:Int,_ b:Int)->NotebookPlan{
        let negative=a<b,top=max(a,b),bottom=min(a,b),n=max(digits(a).count,digits(b).count),w=n+2,last=w-1
        var ad=digits(top),bd=digits(bottom)
        while ad.count<n{ad.append(0)}
        while bd.count<n{bd.append(0)}
        var grid=ready(5,w),steps:[NotebookStep]=[]
        write(top,1,last,&grid);write(bottom,2,last,&grid);grid[2][0]="−";bar(3,&grid)
        steps.append(step(grid,"رتّب الطرح",negative ? "المطروح منه أصغر؛ نحسب فرق العددين بعد تبديلهما ثم نضع إشارة السالب." : "نضع العدد الأكبر في الأعلى، ونبدأ بطرح الآحاد."))
        for i in 0..<n{
            let col=last-i
            if ad[i]<bd[i]{
                var j=i+1
                while j<n && ad[j]==0{j+=1}
                if j<n{
                    ad[j]-=1
                    grid[0][last-j]=String(ad[j])
                    steps.append(step(grid,"استلف من "+place(j),"لا يكفي \(ad[i]) لطرح \(bd[i])، فنأخذ وحدة من "+place(j)+".", [c(1,last-j),c(1,col)],[NotebookArrow(from:c(1,last-j),to:c(1,col))]))
                    if j>i+1{
                        for k in stride(from:j-1,through:i+1,by:-1){
                            ad[k]=9;grid[0][last-k]="9"
                            steps.append(step(grid,"مرّر الاستلاف","نحوّل الوحدة المستلفة إلى عشر وحدات في المنزلة الأدنى، ونمرّر واحدة؛ يبقى 9 في "+place(k)+".",[c(0,last-k)],[NotebookArrow(from:c(0,last-k),to:c(1,last-k+1))]))
                        }
                    }
                    ad[i]+=10;grid[0][col]=String(ad[i])
                    steps.append(step(grid,"أضف العشرة المستلفة","تصبح قيمة "+place(i)+" \(ad[i]) بدل الرقم السابق، حتى نتمكن من الطرح.",[c(0,col),c(2,col)]))
                }
            }
            let val=ad[i]-bd[i]
            steps.append(step(grid,"اطرح "+place(i),"نحسب \(ad[i]) − \(bd[i]) = \(val).",[c(grid[0][col].isEmpty ? 1:0,col),c(2,col)],[NotebookArrow(from:c(2,col),to:c(4,col))],"ما ناتج الطرح في هذه المنزلة؟",String(val)))
            grid[4][col]=String(val)
            steps.append(step(grid,"اكتب الرقم","نكتب \(val) تحت "+place(i)+"، ثم ننتقل إلى الخانة التالية.",[c(4,col)]))
        }
        if negative{grid[4][0]="−"}
        steps.append(step(grid,"الناتج الصحيح","إذن الناتج \(q.displayAnswer). للتحقق، نجمع الناتج مع المطروح فنحصل على العدد الأول."))
        return .init(question:q,steps:steps,summary:"نطرح من اليمين، ونستلف عشرة عندما تكون الخانة العليا أصغر، ثم نتحقق بالجمع.")
    }

    static func multiply(_ q:Question,_ a:Int,_ b:Int)->NotebookPlan{
        let ad=digits(a),bd=digits(b),n=ad.count+bd.count,w=n+2,last=w-1,firstPartial=4,sumBar=firstPartial+bd.count,resultRow=sumBar+1
        var grid=ready(resultRow+1,w),steps:[NotebookStep]=[]
        write(a,1,last,&grid);write(b,2,last,&grid);grid[2][0]="×";bar(3,&grid)
        steps.append(step(grid,"اكتب العددين عموديًا","نحاذي الآحاد، ونضع علامة الضرب وخطًا أسفل العددين. نبدأ بأقصى اليمين."))
        var partials:[Int]=[]
        for j in bd.indices{
            let d=bd[j],r=firstPartial+j,shift=last-j
            grid[0]=Array(repeating:"",count:w)
            if j>0{
                for k in 0..<j{grid[r][last-k]="0"}
                steps.append(step(grid,"جهّز "+place(j),"هذا الرقم في "+place(j)+"، لذلك نكتب \(j) صفرًا من اليمين قبل الضرب.",[c(2,last-j),c(r,last)] ,[NotebookArrow(from:c(2,last-j),to:c(r,shift))]))
            }
            var carry=0
            for i in ad.indices{
                let col=last-i,target=shift-i,old=carry,total=ad[i]*d+carry
                steps.append(step(grid,"اضرب "+place(i),"نضرب \(d) × \(ad[i])"+(old>0 ? " ثم نضيف \(old) المحمول":"")+" = \(total).",[c(2,last-j),c(1,col)],[NotebookArrow(from:c(2,last-j),to:c(1,col)),NotebookArrow(from:c(1,col),to:c(r,target))],"ما الناتج قبل كتابة الرقم؟",String(total)))
                grid[r][target]=String(total%10);carry=total/10
                if col>0{grid[0][col-1]=carry>0 ? String(carry):""}
                steps.append(step(grid,"اكتب الرقم والحمل",carry>0 ? "نكتب \(total%10) في صف الناتج ونحمل \(carry) إلى الخانة التالية." : "نكتب \(total%10) في هذه الخانة؛ لا يوجد حمل جديد.",[c(r,target)]+(carry>0 ? [c(0,col-1)]:[])))
            }
            if carry>0{grid[r][shift-ad.count]=String(carry);steps.append(step(grid,"أنهِ صف الضرب","نكتب المحمول الأخير \(carry) لأنه لا توجد أرقام أخرى في الأعلى.",[c(r,shift-ad.count)]))}
            var multiplier=1;for _ in 0..<j{multiplier*=10}
            partials.append(a*d*multiplier)
            steps.append(step(grid,"ناتج "+place(j),"اكتمل الصف: \(a) × \(d*multiplier) = \(partials.last ?? 0)."))
        }
        grid[0]=Array(repeating:"",count:w)
        bar(sumBar,&grid)
        if bd.count>1{grid[sumBar-1][0]="+"}
        steps.append(step(grid,"اجمع النواتج الجزئية","نجمع صفوف النواتج، منزلة منزلة بدءًا بالآحاد."))
        var carry=0
        for i in 0..<n{
            let col=last-i
            let values=partials.map{p in let ds=digits(p);return i<ds.count ? ds[i]:0}
            let oldCarry=carry,total=values.reduce(carry,+)
            if i>=digits(a*b).count && total==0{break}
            let sources=bd.indices.map{c(firstPartial+$0,col)}
            steps.append(step(grid,"اجمع عمود "+place(i),values.map{String($0)}.joined(separator:" + ")+(oldCarry>0 ? " + \(oldCarry) المحمول":"")+" = \(total).",sources,sources.map{NotebookArrow(from:$0,to:c(resultRow,col))},"كم مجموع العمود؟",String(total)))
            grid[resultRow][col]=String(total%10);carry=total/10
            if carry>0 && col>0{grid[0][col-1]=String(carry)}
            steps.append(step(grid,"اكتب في الناتج النهائي",carry>0 ? "نكتب \(total%10)، ونحمل \(carry) إلى العمود التالي." : "نكتب \(total%10) تحت هذا العمود.",[c(resultRow,col)]))
        }
        steps.append(step(grid,"الناتج النهائي","بعد جمع كل الأعمدة، الناتج هو \(q.displayAnswer)."))
        return .init(question:q,steps:steps,summary:"اضرب كل رقم من الأسفل في أرقام الأعلى، اكتب الحمل، حرّك صف العشرات بإضافة صفر، ثم اجمع النواتج عموديًا.")
    }

    static func divide(_ q:Question,_ a:Int,_ b:Int)->NotebookPlan{
        let ds=String(a).compactMap{Int(String($0))},prefix=String(b).count+2,w=prefix+ds.count+1,last=w-1
        var grid=ready(4+ds.count*3,w),steps:[NotebookStep]=[]
        write(a,2,last,&grid);write(b,2,prefix-2,&grid);grid[2][prefix-1]=")"
        for col in prefix..<w{grid[1][col]="—"}
        steps.append(step(grid,"رتب القسمة المطولة","نكتب المقسوم \(a) داخل القوس، والمقسوم عليه \(b) خارجه. نبدأ من أقصى اليسار."))
        var remainder=0,quotient=0
        for (i,d) in ds.enumerated(){
            let col=last-ds.count+1+i,row=3+i*3,current=remainder*10+d
            write(current,row,col,&grid)
            steps.append(step(grid,i==0 ? "ابدأ بالرقم الأول":"أنزل الرقم التالي","ننزل \(d) بجوار الباقي \(remainder)، فيصبح العدد الحالي \(current).",[c(2,col),c(row,col)],[NotebookArrow(from:c(2,col),to:c(row,col))]))
            let digit=current/b,product=digit*b
            quotient=quotient*10+digit
            steps.append(step(grid,"اقسم","كم مرة يدخل \(b) في \(current) دون أن نتجاوزه؟ \(digit) مرات.",[c(row,col)],[NotebookArrow(from:c(row,col),to:c(0,col))],"ما رقم خارج القسمة؟",String(digit)))
            grid[0][col]=String(digit);write(product,row+1,col,&grid)
            grid[row+1][0]="−"
            steps.append(step(grid,"اضرب واكتب تحت العدد","نضرب \(digit) × \(b) = \(product)، ونكتب \(product) أسفل \(current) استعدادًا للطرح.",[c(0,col),c(row+1,col)],[NotebookArrow(from:c(0,col),to:c(row+1,col))]))
            remainder=current-product
            write(remainder,row+2,col,&grid)
            steps.append(step(grid,"اطرح","\(current) − \(product) = \(remainder). "+(i+1<ds.count ? "ننزل الرقم التالي.":"انتهت الأرقام."),[c(row,col),c(row+1,col),c(row+2,col)],[NotebookArrow(from:c(row+1,col),to:c(row+2,col))],"ما الباقي الآن؟",String(remainder)))
        }
        let desc = remainder==0 ? "خارج القسمة \(quotient)، والباقي صفر." : "خارج القسمة الصحيح \(quotient) والباقي \(remainder). ويمكن كتابة الناتج \(quotient) + \(remainder)/\(b) ≈ \(q.displayAnswer)."
        steps.append(step(grid,"النتيجة",desc))
        return .init(question:q,steps:steps,summary:"اقسم، اضرب، اطرح، ثم أنزل الرقم التالي؛ كرر حتى تنتهي الأرقام. \(desc)")
    }
    static func conceptual(_ q:Question)->NotebookPlan{
        let nums=q.prompt.split(whereSeparator:{!("0123456789.".contains($0))}).compactMap{Double($0)}
        var rows=[[q.prompt],[""],[""],[""]]
        var steps=[step(rows,"اقرأ المسألة",q.topic.tip)]
        var reason=q.explanation
        switch q.topic{
        case .fractions where nums.count==4:
            let a=Int(nums[0]),b=Int(nums[1]),c=Int(nums[2]),d=Int(nums[3])
            let denominator=b*d
            if b==d {
                rows[1]=["\(a)/\(b) + \(c)/\(b)"]
                steps.append(step(rows,"المقامات متساوية","المقامان \(b)، إذن نجمع البسطين فقط."))
                rows[2]=["(\(a)+\(c))/\(b) = \(a+c)/\(b)"]
                reason="نجمع البسطين \(a) + \(c) = \(a+c) ونبقي المقام \(b)، ثم نبسّط."
            }else{
                rows[1]=["\(a*d)/\(denominator) + \(c*b)/\(denominator)"]
                steps.append(step(rows,"وحّد المقام","نضرب البسط والمقام في العدد نفسه لكل كسر حتى يصبح المقام \(denominator)."))
                rows[2]=["\(a*d+c*b)/\(denominator)"]
                reason="نجمع البسطين ونبقي المقام المشترك."
            }
        case .decimals where nums.count==2:
            rows[1]=[Question.format(nums[0])+" + "+Question.format(nums[1])]
            steps.append(step(rows,"حاذِ الفواصل","نرتب الفاصلة العشرية تحت الفاصلة، ونضيف أصفارًا فقط للمحاذاة."))
            rows[2]=[q.explanation]
        case .percent where nums.count>=2:
            rows[1]=["\(Question.format(nums[0])) ÷ 100 = \(Question.format(nums[0]/100))"]
            steps.append(step(rows,"حوّل النسبة","نقسم النسبة المئوية على 100 لتحويلها إلى عدد عشري."))
            rows[2]=["\(Question.format(nums[0]/100)) × \(Question.format(nums[1]))"]
            reason="نضرب العدد العشري في العدد المطلوب."
        case .powers where nums.count>=1:
            rows[1]=["\(Question.format(nums[0])) × \(Question.format(nums[0]))"]
            steps.append(step(rows,"حوّل التربيع إلى ضرب","الأس 2 يعني ضرب العدد في نفسه."))
            rows[2]=[q.explanation]
        case .roots:
            rows[1]=[q.explanation];steps.append(step(rows,"ابحث عن العدد","نبحث عن العدد الذي يحقق العدد داخل الجذر عند ضربه في نفسه."))
        case .equations:
            rows[1]=[q.explanation];steps.append(step(rows,"اعزل x","نفذ العملية العكسية على الطرفين؛ نطرح الحد المضاف."))
        case .order:
            rows[1]=[q.explanation];steps.append(step(rows,"ابدأ بالضرب","الضرب أسبق من الجمع، لذلك نحسبه أولًا."))
        default:
            rows[1]=[q.explanation];steps.append(step(rows,"طبق القاعدة",q.topic.tip))
        }
        steps.append(step(rows,"احسب",reason))
        rows[3]=["= "+q.displayAnswer]
        steps.append(step(rows,"النتيجة","الإجابة الصحيحة هي \(q.displayAnswer)."))
        return .init(question:q,steps:steps,summary:reason)
    }
    static func similar(to q:Question)->Question{
        if let (a,b)=integerPair(q),[.multiply,.add,.subtract,.divide,.mental].contains(q.topic){
            func sample(_ x:Int)->Int {
                let d=String(x).count
                if d==1{return Int.random(in:1...9)}
                var low=1;for _ in 1..<d{low*=10}
                return Int.random(in:low...(low*10-1))
            }
            for _ in 0..<24 {
                let x=sample(a),y=sample(b)
                let next:Question?
                if q.topic == .divide{
                    let divisor=max(1,y),quotient=max(1,sample(max(1,a/max(1,b))))
                    next=custom(.divide,divisor*quotient,divisor)
                }else if q.topic == .subtract && a>=b{next=custom(q.topic,max(x,y),min(x,y))}
                else{next=custom(q.topic,x,y)}
                if let next,next.id != q.id{return next}
            }
        }
        for _ in 0..<20{
            let next=Practice.make(q.topic,Int.random(in:2...12),Int.random(in:2...12),reverse:q.prompt.contains("?"))
            if next.id != q.id{return next}
        }
        return Practice.make(q.topic,13,7,reverse:q.prompt.contains("?"))
    }
    static func diagnosis(_ q:Question,_ input:String)->String{
        guard let value=Question.parse(input),value.isFinite else{return "لم تصل إجابة رقمية كاملة. نراجع المسألة الأصلية ثم نطبقها من جديد."}
        if q.accepts(input){return "إجابتك صحيحة. راجع الخطوات لتثبيت الطريقة."}
        if let (a,b)=integerPair(q){
            if q.topic == .multiply && b>=10{
                let unshifted=digits(b).reduce(0){$0+a*$1}
                if abs(value-Double(unshifted))<0.000001{return "إجابتك تتفق مع نواتج الضرب دون إزاحة المنازل؛ قد تكون نسيت صفر العشرات. سنراجع الصف الثاني."}
                if abs(value-Double(a*(b%10)))<0.000001{return "إجابتك تساوي حاصل ضرب الآحاد فقط؛ ربما لم تضرب رقم العشرات."}
            }
            if q.topic == .add{
                let ad=digits(a),bd=digits(b);var base=1,total=0
                for i in 0..<max(ad.count,bd.count){let x=i<ad.count ? ad[i]:0,y=i<bd.count ? bd[i]:0;total+=(x+y)%10*base;base*=10}
                if abs(value-Double(total))<0.000001{return "إجابتك تشبه الجمع دون ترحيل الحمل. سنراجع خطوة حمل العشرة."}
            }
            if q.topic == .subtract && a>=b{
                let ad=digits(a),bd=digits(b);var base=1,total=0
                for i in 0..<max(ad.count,bd.count){let x=i<ad.count ? ad[i]:0,y=i<bd.count ? bd[i]:0;total+=abs(x-y)*base;base*=10}
                if abs(value-Double(total))<0.000001{return "يبدو أن الإجابة تشبه طرح الأصغر من الأكبر في كل عمود دون استلاف. سنراجع الاستلاف الصحيح."}
            }
        }
        return "إجابتك \(input) تختلف عن الناتج الصحيح \(q.displayAnswer). لا يمكن تحديد خطوة الخطأ من الناتج وحده؛ جرّب أسئلة التحقق داخل الشرح لمعرفة أين تعثرت."
    }
}

// Pure layout model used by the Canvas and regression tests. The grid fits
// within the page and remains centered for narrow/wide layouts and Arabic UI.
struct NotebookLayout {
    let cellWidth:Double
    let originX:Double
    let totalWidth:Double
    init(width:Double,columns:Int,rows:Int){
        let safeWidth=max(1,width)
        let count=max(1,columns)
        let padding=min(24,safeWidth*0.08)
        cellWidth=min(44,max(0.1,(safeWidth-padding*2)/Double(count)))
        totalWidth=cellWidth*Double(count)
        originX=(safeWidth-totalWidth)/2
    }
}
