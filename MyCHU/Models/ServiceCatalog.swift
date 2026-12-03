import Foundation

struct CampusService: Identifiable, Hashable {
    enum Category: String, CaseIterable, Identifiable {
        case study = "学习教务", life = "校园生活", resources = "资源与工具"
        var id: String { rawValue }
    }
    enum Capture: String { case schedule, grades, exams }
    enum NativePage: String { case chargingPile }
    let id: String
    let name: String
    let subtitle: String
    let symbol: String
    let category: Category
    let address: String?
    var capture: Capture? = nil
    var nativePage: NativePage? = nil
    var limitation: String? = nil
    var url: URL? { address.flatMap(URL.init(string:)) }

    static let login = CampusService(id: "login",name: "统一身份认证",subtitle: "在学校官方页面登录",symbol: "person.badge.key", category: .study,address: "https://ids.chd.edu.cn/authserver/login?service=https%3A%2F%2Fportal.chd.edu.cn%2Flogin")
    static let all: [CampusService] = [
        .init(id: "schedule",name: "教务课表",subtitle: "自动查询学期课表与原生周历",symbol: "calendar",category: .study,address: "http://bkjw.chd.edu.cn/eams/home.action",capture: .schedule),
        .init(id: "grades",name: "成绩查询",subtitle: "自动查询历史成绩与学分",symbol: "chart.bar.xaxis",category: .study,address: "http://bkjw.chd.edu.cn/eams/teach/grade/course/person!historyCourseGrade.action?projectType=MAJOR",capture: .grades),
        .init(id: "exams",name: "考试安排",subtitle: "自动查询当前学期全部考试批次",symbol: "pencil.and.list.clipboard",category: .study,address: "http://bkjw.chd.edu.cn/eams/stdExamTable.action",capture: .exams),
        .init(id: "graduate",name: "研究生教务",subtitle: "研究生个人课表与课程管理",symbol: "graduationcap",category: .study,address: "https://yjs.chd.edu.cn/py/page/student/grkcgl.htm"),
        .init(id: "graduate-grades",name: "研究生成绩",subtitle: "自动查询研究生成绩",symbol: "chart.xyaxis.line",category: .study,address: "https://yjs.chd.edu.cn/py/page/student/cjgrcx.htm",capture: .grades),
        .init(id: "graduate-exams",name: "研究生考试",subtitle: "自动查询研究生考试",symbol: "doc.text",category: .study,address: "https://yjs.chd.edu.cn/py/page/student/grksap.htm",capture: .exams),
        .init(id: "syllabus",name: "全校排课",subtitle: "课程大纲与开课信息",symbol: "list.bullet.rectangle",category: .study,address: "http://bkjw.chd.edu.cn/eams/stdSyllabus.action"),
        .init(id: "classroom",name: "空教室",subtitle: "Roomis 教室与预约",symbol: "door.left.hand.open",category: .study,address: "https://roomis.chd.edu.cn/console/booking/spaces"),
        .init(id: "recording",name: "课堂直录播",subtitle: "课程直播与录像",symbol: "play.rectangle",category: .study,address: "https://zlb.chd.edu.cn/jy-mobile-resourcemanage-ui/#/liveList"),
        .init(id: "library",name: "图书馆",subtitle: "馆藏查询与读者服务",symbol: "books.vertical",category: .study,address: "http://opac.chd.edu.cn/"),
        .init(id: "tronclass",name: "畅课",subtitle: "课程、课件与作业",symbol: "book.closed",category: .study,address: "https://course-online.chd.edu.cn/login?next=%2Fuser%2Findex"),
        .init(id: "tronclass-mobile",name: "移动畅课",subtitle: "移动课程门户",symbol: "iphone.gen3",category: .study,address: "https://mobile2.chd.edu.cn/"),
        .init(id: "experiment",name: "实验选课",subtitle: "实验课程与选课管理",symbol: "flask",category: .study,address: "http://chdsyxk.chd.edu.cn:8088/caslogin.aspx"),
        .init(id: "evaluation",name: "评教系统",subtitle: "教学质量评价",symbol: "checkmark.bubble",category: .study,address: "https://jxzlpj.chd.edu.cn:8080/api/manage/cas/toUrl?type=mobile"),
        .init(id: "second",name: "第二课堂",subtitle: "第二课堂活动与学分",symbol: "sparkles",category: .study,address: "https://win.9xueqi.com/#/home"),
        .init(id: "sports",name: "体育系统",subtitle: "体育课程与体测服务",symbol: "figure.run",category: .study,address: "https://stuh5.chd.edu.cn/"),
        .init(id: "campus",name: "我在长大",subtitle: "学工服务与校园事务",symbol: "building.2",category: .life,address: "https://gwwzxy.chd.edu.cn/h5/mobile/basicinfo/index/home/homeStudent"),
        .init(id: "portal",name: "信息门户",subtitle: "通知公告、办事与个人事务",symbol: "bell.badge",category: .life,address: "https://portal.chd.edu.cn/login"),
        .init(id: "calendar",name: "校历",subtitle: "学校官方校园门户",symbol: "calendar.badge.clock",category: .life,address: "https://app.chd.edu.cn/"),
        .init(id: "bus",name: "通勤车",subtitle: "班车查询与预约",symbol: "bus",category: .life,address: "https://bus.chd.edu.cn/bus/select"),
        .init(id: "network",name: "校园网",subtitle: "校园网自助服务",symbol: "wifi",category: .life,address: "https://wlfw.chd.edu.cn:8800/"),
        .init(id: "parcel",name: "淘宝取件码",subtitle: "校园驿站身份码",symbol: "shippingbox",category: .life,address: "https://pages-fast.m.taobao.com/wow/z/uniapp/1100333/last-mile-fe/m-end-school-tab/home"),
        .init(id: "electricity",name: "宿舍电费",subtitle: "原生接口尚未接入",symbol: "bolt",category: .life,address: nil,limitation: "上游使用专门的宿舍认证与电费接口。本版尚未移植该协议，不能在此查询实时余额。"),
        .init(id: "socket",name: "云达人插座",subtitle: "蓝牙设备协议尚未移植",symbol: "powerplug",category: .life,address: nil,limitation: "本版未实现插座扫码与 BLE 通信。Android 的经典蓝牙 SPP 协议也不能直接移植到普通 iOS 应用。请使用设备官方客户端。"),
        .init(id: "charging",name: "空闲充电桩",subtitle: "查询充电桩实时空闲状态",symbol: "ev.charger",category: .life,address: nil,nativePage: .chargingPile),
        .init(id: "xuexin",name: "学信网",subtitle: "学籍学历信息",symbol: "person.text.rectangle",category: .resources,address: "https://account.chsi.com.cn/passport/login"),
        .init(id: "docs",name: "可信文档",subtitle: "学校可信文档服务",symbol: "doc.badge.checkmark",category: .resources,address: "https://kxwdk.chd.edu.cn/index.html"),
        .init(id: "resources",name: "频道资料站",subtitle: "学习资料与文档",symbol: "tray.full",category: .resources,address: "https://qbot.evian.asia/"),
        .init(id: "mail",name: "校园邮箱",subtitle: "使用学校邮箱官方网页",symbol: "envelope",category: .resources,address: "https://mail.chd.edu.cn/",limitation: "使用邮箱网页服务。本版未实现上游 IMAP / SMTP 原生收发协议。"),
        .init(id: "clinic",name: "电脑义诊",subtitle: "信息大支团服务表单",symbol: "laptopcomputer",category: .resources,address: "http://chdinfodazhituan.mikecrm.com/eIh24Dc")
    ]
    static func named(_ id: String) -> CampusService { all.first { $0.id == id }! }
}
