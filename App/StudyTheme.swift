import SwiftUI
import UIKit

enum StudyTheme {
    static let indigo = Color(red:0.29,green:0.25,blue:0.78)
    static let mint = Color(red:0.01,green:0.55,blue:0.49)
    static let gold = Color(red:0.95,green:0.58,blue:0.14)
    static let berry = Color(red:0.80,green:0.27,blue:0.57)
    static let sky = Color(red:0.20,green:0.54,blue:0.85)
    static let canvas = Color(uiColor:UIColor{traits in
        traits.userInterfaceStyle == .dark ? UIColor(red:0.07,green:0.08,blue:0.14,alpha:1):UIColor(red:0.96,green:0.97,blue:1,alpha:1)
    })
    static let card = Color(uiColor:UIColor{traits in
        traits.userInterfaceStyle == .dark ? UIColor(red:0.13,green:0.15,blue:0.23,alpha:1):.white
    })
    static let hero = LinearGradient(colors:[indigo,Color(red:0.40,green:0.29,blue:0.83),sky],startPoint:.topLeading,endPoint:.bottomTrailing)
}

// Original vector mascot rendered by SwiftUI, crisp on every device.
struct ProfessorMascot:View {
    var happy:Bool = true
    var body:some View{
        Canvas{context,size in
            let scale=min(size.width,size.height)/120
            let ox=(size.width-120*scale)/2,oy=(size.height-120*scale)/2
            func box(_ x:CGFloat,_ y:CGFloat,_ w:CGFloat,_ h:CGFloat)->CGRect{CGRect(x:ox+x*scale,y:oy+y*scale,width:w*scale,height:h*scale)}
            func ellipse(_ x:CGFloat,_ y:CGFloat,_ w:CGFloat,_ h:CGFloat,_ color:Color){context.fill(Path(ellipseIn:box(x,y,w,h)),with:.color(color))}
            func rounded(_ x:CGFloat,_ y:CGFloat,_ w:CGFloat,_ h:CGFloat,_ r:CGFloat,_ c:Color){context.fill(Path(roundedRect:box(x,y,w,h),cornerRadius:r*scale),with:.color(c))}
            func point(_ x:CGFloat,_ y:CGFloat)->CGPoint{CGPoint(x:ox+x*scale,y:oy+y*scale)}
            func line(_ coordinates:[CGPoint],_ color:Color,_ width:CGFloat){
                guard let first=coordinates.first else{return};var p=Path();p.move(to:first);for x in coordinates.dropFirst(){p.addLine(to:x)}
                context.stroke(p,with:.color(color),style:StrokeStyle(lineWidth:width*scale,lineCap:.round,lineJoin:.round))
            }
            let navy=Color(red:0.14,green:0.20,blue:0.38),skin=Color(red:1,green:0.76,blue:0.55)
            ellipse(7,7,106,106,.white.opacity(0.16))
            ellipse(25,82,70,42,.white)
            rounded(51,78,18,21,6,skin)
            rounded(43,91,36,26,7,StudyTheme.mint)
            // coat lapels and pocket
            line([point(39,89),point(52,106),point(43,114)],navy.opacity(0.5),2)
            line([point(81,89),point(68,106),point(77,114)],navy.opacity(0.5),2)
            rounded(78,104,13,8,2,StudyTheme.gold)
            ellipse(24,47,13,19,skin);ellipse(83,47,13,19,skin)
            ellipse(30,23,60,62,skin)
            // Fluffy scientist hair
            ellipse(26,17,23,30,.white);ellipse(39,10,25,29,.white);ellipse(57,8,25,29,.white);ellipse(76,15,19,30,.white)
            ellipse(29,25,14,28,.white);ellipse(78,25,14,28,.white)
            // Round glasses and eyes
            for x in [CGFloat(36),CGFloat(65)]{
                ellipse(x,43,21,21,.white.opacity(0.45))
                context.stroke(Path(ellipseIn:box(x,43,21,21)),with:.color(navy),lineWidth:2.5*scale)
                ellipse(x+8,50,5,7,navy)
            }
            line([point(57,52),point(65,52)],navy,2.6)
            line([point(59,55),point(57,64),point(63,64)],.brown.opacity(0.55),1.5)
            ellipse(36,66,9,4,.pink.opacity(0.35));ellipse(76,66,9,4,.pink.opacity(0.35))
            var smile=Path();smile.move(to:point(52,70));smile.addQuadCurve(to:point(68,70),control:point(60,happy ? 82:70))
            context.stroke(smile,with:.color(navy),style:StrokeStyle(lineWidth:2.5*scale,lineCap:.round))
            // Stars and pencil
            line([point(12,26),point(12,42)],StudyTheme.gold,3);line([point(4,34),point(20,34)],StudyTheme.gold,3)
            line([point(103,62),point(103,76)],.white,2.7);line([point(96,69),point(110,69)],.white,2.7)
        }.accessibilityLabel(happy ? "الأستاذ مازن يشجعك":"الأستاذ مازن يساعدك")
    }
}

struct StudyCalendar:View{
    let attempts:[Attempt]
    @State private var month=0
    private var calendar:Calendar{var c=Calendar(identifier:.gregorian);c.locale=Locale(identifier:"ar_SA");return c}
    private var monthDate:Date{calendar.date(byAdding:.month,value:month,to:Date()) ?? Date()}
    private var days:[Date?]{
        guard let start=calendar.dateInterval(of:.month,for:monthDate)?.start,let range=calendar.range(of:.day,in:.month,for:start) else{return []}
        let blanks=(calendar.component(.weekday,from:start)-calendar.firstWeekday+7)%7
        return Array(repeating:nil,count:blanks)+range.map{calendar.date(byAdding:.day,value:$0-1,to:start)}
    }
    var body:some View{
        VStack(alignment:.leading,spacing:12){
            HStack{
                Button{month=max(-24,month-1)}label:{Image(systemName:"chevron.right").frame(width:44,height:44)}.accessibilityLabel("الشهر السابق")
                Spacer()
                Text(monthDate.formatted(.dateTime.month(.wide).year().locale(Locale(identifier:"ar_SA")))).font(.headline)
                Spacer()
                Button{month=min(0,month+1)}label:{Image(systemName:"chevron.left").frame(width:44,height:44)}.disabled(month==0).accessibilityLabel("الشهر التالي")
            }
            LazyVGrid(columns:Array(repeating:GridItem(.flexible(minimum:0),spacing:4),count:7),spacing:5){
                ForEach(0..<7,id:\.self){index in
                    Text(calendar.veryShortStandaloneWeekdaySymbols[(calendar.firstWeekday-1+index)%7])
                        .font(.caption2).foregroundStyle(.secondary)
                }
                ForEach(Array(days.enumerated()),id:\.offset){_,day in
                    if let day{
                        let count=attempts.filter{calendar.isDate($0.date,inSameDayAs:day)}.count
                        Text("\(calendar.component(.day,from:day))").font(.caption.bold()).frame(maxWidth:.infinity).frame(height:36)
                            .foregroundStyle(count>0 ? .white:Color.primary)
                            .background(count>0 ? StudyTheme.mint : Color.secondary.opacity(0.08),in:RoundedRectangle(cornerRadius:9))
                            .accessibilityLabel("\(day.formatted(date:.abbreviated,time:.omitted)): \(count) سؤال")
                    }else{Color.clear.frame(height:36)}
                }
            }
            Label("الأيام الملوّنة هي أيام التدريب",systemImage:"calendar.badge.checkmark").font(.caption).foregroundStyle(.secondary)
        }.panel().accessibilityIdentifier("stats.calendar")
    }
}
