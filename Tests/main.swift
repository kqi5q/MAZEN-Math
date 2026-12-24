import Foundation
var checks = 0
func check(_ condition: @autoclosure () -> Bool) {
    precondition(condition(), "Test failed at check \(checks)")
    checks += 1
}
for a in 1...12 {
    for b in 1...12 {
        check(Practice.make(.multiply,a,b).answer == Double(a*b))
        check(Practice.make(.divide,a,b).answer == Double(b))
        check(Practice.make(.add,a,b).answer == Double(a+b))
        check(Practice.make(.subtract,a,b).answer == Double(b))
        check(Practice.make(.multiply,a,b,reverse:true).answer == Double(b))
    }
    let quiz = Practice.quiz(topic:.multiply,table:a,difficulty:1,count:12)
    check(quiz.count == 12)
    check(Set(quiz.map(\.id)).count == 12)
}
check(Practice.make(.multiply,7,8).accepts("٥٦"))
check(Practice.make(.multiply,7,8).accepts("56"))
check(!Practice.make(.multiply,7,8).accepts("55"))
check(Question.parse("١/٢") == 0.5)
check(Question.parse("٠٫٥") == 0.5)
for t in Topic.allCases {
    for q in Practice.lesson(t,table:1) {
        check(q.answer.isFinite)
        check(q.accepts(q.displayAnswer))
        check(q.options.count == 4)
    }
}
print("Passed \(checks) arithmetic checks")
for topic in [Topic.add,.subtract,.multiply,.divide] {
    for (a,b) in [(53,62),(22,24),(502,178),(1000,999),(12,7),(0,5),(999999,999999)] {
        guard let q=NotebookPlan.custom(topic,a,b) else {preconditionFailure("Missing question")}
        let p=NotebookPlan.make(q)
        check(p.steps.count>2)
        check(p.summary.count>10)
        for step in p.steps {
            for cell in step.highlights {
                check(step.grid.indices.contains(cell.row))
                check(step.grid[cell.row].indices.contains(cell.column))
            }
        }
        check(p.steps.last!.detail.contains(q.displayAnswer) || topic == .divide)
        check(NotebookPlan.similar(to:q).id != q.id)
    }
}
check(NotebookPlan.custom(.divide,12,0)==nil)
check(NotebookPlan.diagnosis(NotebookPlan.custom(.multiply,53,62)!,"424").contains("صفر العشرات"))
check(NotebookPlan.diagnosis(NotebookPlan.custom(.add,29,38)!,"57").contains("الحمل"))
check(NotebookPlan.diagnosis(NotebookPlan.custom(.subtract,52,38)!,"26").contains("استلاف"))
print("Passed \(checks) total arithmetic and notebook checks")
for width in [200.0,280.0,320.0,375.0,393.0,430.0,600.0,1024.0] {
    for columns in 1...20 {
        let layout=NotebookLayout(width:width,columns:columns,rows:4)
        check(layout.cellWidth>0)
        check(layout.originX>=0)
        check(layout.originX+layout.totalWidth<=width+0.0001)
        check(abs(layout.originX-(width-layout.originX-layout.totalWidth))<0.0001)
    }
}
print("Passed \(checks) arithmetic, notebook and layout checks")
