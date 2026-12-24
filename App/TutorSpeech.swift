import SwiftUI
import AVFoundation

// Voice selection and lifecycle are shared by the notebook, lessons and settings.
// The user can download an enhanced voice in iOS Accessibility; no network API is used.
@MainActor final class TutorSpeech: NSObject, ObservableObject, AVSpeechSynthesizerDelegate {
    @Published private(set) var busy=false
    @Published private(set) var paused=false
    @Published private(set) var progress=0.0
    @Published private(set) var unavailable=false
    private let synthesizer=AVSpeechSynthesizer()
    private var current:AVSpeechUtterance?
    override init(){super.init();synthesizer.delegate=self}
    static var arabicVoices:[AVSpeechSynthesisVoice] {
        AVSpeechSynthesisVoice.speechVoices().filter{$0.language.hasPrefix("ar")}.sorted{a,b in
            if a.quality.rawValue != b.quality.rawValue {return a.quality.rawValue>b.quality.rawValue}
            if (a.language=="ar-SA") != (b.language=="ar-SA") {return a.language=="ar-SA"}
            return a.name<b.name
        }
    }
    static func selected(_ identifier:String)->AVSpeechSynthesisVoice?{
        if !identifier.isEmpty,let requested=arabicVoices.first(where:{$0.identifier==identifier}){return requested}
        return arabicVoices.first ?? AVSpeechSynthesisVoice(language:"ar-SA")
    }
    static func label(_ voice:AVSpeechSynthesisVoice)->String {
        let quality=voice.quality == .default ? "أساسي" : "محسّن"
        return "\(voice.name) • \(voice.language) • \(quality)"
    }
    func speak(_ raw:String,voice identifier:String,rate:Double){
        stop()
        guard let voice=Self.selected(identifier) else{unavailable=true;progress=1;return}
        unavailable=false
        let utterance=AVSpeechUtterance(string:MathSpokenText.make(raw))
        utterance.voice=voice
        let safeRate=rate.isFinite ? min(1.5,max(0.55,rate)):1
        utterance.rate=min(AVSpeechUtteranceMaximumSpeechRate,max(AVSpeechUtteranceMinimumSpeechRate,AVSpeechUtteranceDefaultSpeechRate*Float(safeRate)*0.86))
        utterance.pitchMultiplier=1
        utterance.volume=0.95
        utterance.preUtteranceDelay=0.05
        utterance.postUtteranceDelay=0.12
        current=utterance;busy=true;paused=false;progress=0
        synthesizer.speak(utterance)
    }
    func pause(){
        guard busy,!paused else{return}
        if synthesizer.pauseSpeaking(at:.immediate){paused=true}
    }
    func resume(){
        guard busy,paused else{return}
        if synthesizer.continueSpeaking(){paused=false}
    }
    func stop(){
        current=nil;busy=false;paused=false;progress=1
        if synthesizer.isSpeaking || synthesizer.isPaused {synthesizer.stopSpeaking(at:.immediate)}
    }
    nonisolated func speechSynthesizer(_ synthesizer:AVSpeechSynthesizer,willSpeakRangeOfSpeechString characterRange:NSRange,utterance:AVSpeechUtterance){
        let fraction=Double(characterRange.location+characterRange.length)/Double(max(1,utterance.speechString.utf16.count))
        Task{@MainActor [weak self] in
            guard let self,self.current===utterance else{return}
            self.progress=min(1,max(self.progress,fraction))
        }
    }
    nonisolated func speechSynthesizer(_ synthesizer:AVSpeechSynthesizer,didFinish utterance:AVSpeechUtterance){
        Task{@MainActor [weak self] in self?.finish(utterance)}
    }
    nonisolated func speechSynthesizer(_ synthesizer:AVSpeechSynthesizer,didCancel utterance:AVSpeechUtterance){
        Task{@MainActor [weak self] in self?.finish(utterance)}
    }
    private func finish(_ utterance:AVSpeechUtterance){
        guard current===utterance else{return}
        current=nil;busy=false;paused=false;progress=1
    }
}

struct VoiceSettings:View{
    @AppStorage("tutorVoice") private var voice=""
    @AppStorage("tutorRate") private var rate=1.0
    @AppStorage("tutorEnabled") private var enabled=true
    @StateObject private var speaker=TutorSpeech()
    var body:some View{
        Toggle("الشرح الصوتي افتراضيًا",isOn:$enabled)
        Picker("صوت المعلم العربي",selection:$voice){
            Text("أفضل صوت متاح تلقائيًا").tag("")
            ForEach(TutorSpeech.arabicVoices,id:\.identifier){v in Text(TutorSpeech.label(v)).tag(v.identifier)}
            if !voice.isEmpty && !TutorSpeech.arabicVoices.contains(where:{$0.identifier==voice}){Text("الصوت السابق غير متاح").tag(voice)}
        }.accessibilityIdentifier("voice.picker")
        HStack{Text("سرعة الصوت");Spacer();Text("\(rate,specifier:"%.2f")×").monospacedDigit()}
        Slider(value:$rate,in:0.55...1.5,step:0.05).accessibilityLabel("سرعة الصوت")
        Button{
            if speaker.busy{speaker.stop()}else{speaker.speak("مرحبًا بك! لنجرب معًا. خمسة ضرب ستة يساوي ثلاثين. أحسنت!",voice:voice,rate:rate)}
        }label:{Label(speaker.busy ? "إيقاف المعاينة":"جرّب صوت المعلم",systemImage:speaker.busy ? "stop.circle":"speaker.wave.2")}
        Text("للأصوات المحسّنة نزّل صوتًا عربيًا من تسهيلات الاستخدام في إعدادات الآيفون. الصوت محلي ومجاني، والجودة تختلف حسب الجهاز.").font(.caption).foregroundStyle(.secondary)
        if speaker.unavailable {Text("لا يوجد صوت عربي متاح؛ نزّل الصوت من إعدادات iOS.").foregroundStyle(.orange)}
        Link("حول Gemini TTS (اختياري مستقبلًا)",destination:URL(string:"https://ai.google.dev/gemini-api/docs/speech-generation")!)
    }
}
