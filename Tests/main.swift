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
