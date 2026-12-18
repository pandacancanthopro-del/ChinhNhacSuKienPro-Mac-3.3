import Foundation

// UUID survives renames and reordering; older V2.x/V3.x JSON remains readable.
struct Song: Codable, Equatable {
    var id:UUID
    var title:String
    var url:String
    init(id:UUID=UUID(),title:String,url:String) {self.id=id;self.title=title;self.url=url}
    enum CodingKeys:String,CodingKey {case id,title,url}
    init(from decoder:Decoder) throws {
        let c=try decoder.container(keyedBy:CodingKeys.self)
        id=(try? c.decode(UUID.self,forKey:.id)) ?? UUID()
        title=try c.decode(String.self,forKey:.title)
        url=try c.decode(String.self,forKey:.url)
    }
}
enum StagePlaybackState:String,Codable {
    case idle, loading, buffering, playing, paused, stopped, ended, failed
    var label:String {
        switch self {
        case .idle:return "Chưa phát"
        case .loading:return "Đang tải"
        case .buffering:return "Đang chờ dữ liệu"
        case .playing:return "Đang phát"
        case .paused:return "Tạm dừng"
        case .stopped:return "Đã dừng"
        case .ended:return "Đã hết bài"
        case .failed:return "Lỗi phát"
        }
    }
}
struct PlaybackAttempt {
    let generation:UUID
    let queueID:UUID?
    private(set) var confirmed=false
    init(generation:UUID,queueID:UUID?) {self.generation=generation;self.queueID=queueID}
    mutating func confirm(_ incoming:UUID)->UUID? {
        guard incoming==generation,!confirmed else{return nil}
        confirmed=true;return queueID
    }
}
struct StageAudio {
    var master:Double=0.7
    var fadeGain:Double=1
    var duckGain:Double=1
    var muted=false
    static func unit(_ n:Double)->Double {n.isFinite ? max(0,min(1,n)) : 0}
    var effective:Double {muted ? 0 : Self.unit(master)*Self.unit(fadeGain)*Self.unit(duckGain)}
    var duckTarget:Double {master>0 ? min(1,0.15/master) : 1}
}
struct StageSession:Codable {
    var schema=1
    var savedAt:Date=Date()
    var queue:[Song]
    var quickSlots:[Song?]
    var current:Song?
    var position:Double
    var music:Double
    var effects:Double
    var muted:Bool
    var hidden:[String]
    var customEffects:[String:String]
}
enum StabilitySelfTest {
    static func run()->Bool {
        let data=Data("[{\"title\":\"A\",\"url\":\"https://youtu.be/dQw4w9WgXcQ\"}]".utf8)
        guard let old=try? JSONDecoder().decode([Song].self,from:data),let first=old.first else{return false}
        let generation=UUID();var a=PlaybackAttempt(generation:generation,queueID:first.id)
        guard a.confirm(UUID())==nil,!a.confirmed,a.confirm(generation)==first.id,a.confirm(generation)==nil else{return false}
        guard let encoded=try? JSONEncoder().encode(old),let read=try? JSONDecoder().decode([Song].self,from:encoded),read==old else{return false}
        var sound=StageAudio(master:0.4,fadeGain:1,duckGain:1,muted:true)
        guard sound.effective==0 else{return false}
        sound.muted=false;sound.fadeGain=0;guard sound.effective==0 else{return false}
        sound.fadeGain=1;guard abs(sound.effective-0.4)<0.00001 else{return false}
        sound.duckGain=sound.duckTarget;guard abs(sound.effective-0.15)<0.00001 else{return false}
        let snapshot=StageSession(queue:old,quickSlots:[first,nil],current:first,position:25,music:0.4,effects:0.6,muted:true,hidden:["fx"],customEffects:[:])
        guard let blob=try? JSONEncoder().encode(snapshot),
              let restored=try? JSONDecoder().decode(StageSession.self,from:blob),
              restored.schema==1,restored.queue==old,restored.quickSlots==snapshot.quickSlots,
              restored.current==first,restored.position==25,restored.muted,
              restored.hidden==["fx"] else{return false}
        return true
    }
}
