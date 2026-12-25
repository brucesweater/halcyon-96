import SwiftUI

/// One block of a made-up 1996 web page.
enum WebBlock {
    case title(L)
    case heading(L)
    case text(L)
    case link(L, String)
    case sprite([String], CGFloat)
    case picture([UInt8])
    case marquee(L)
    case counter(String, Int)
    case rule
    case construction
    case guestbook(String)
    case downloads
    case search
    case news
    case petOfDay
    case myPet
    case scores(String)
    case y2k
    /// A link drawn in the page's own background colour: you have to find it.
    case hidden(String)
    case webring(String)
    /// A gift waiting on a page, given once.
    case gift(String)
    case faq([(L, L)])
}

struct WebPage {
    var title: L
    var background = Color.white
    var ink = Color(hex: 0x141414)
    var accent = Color(hex: 0xC8402E)
    /// Dark pages use their accent colour for links.
    var dark = false
    var blocks: [WebBlock]
    /// False for the 404 page.
    var found = true
}

/// Halcyon Net in 1996: every page Navigator can show.
enum Web {
    static let home = "www.halcyon.com"

    /// The sites that count for the Web Surfer certificate.
    static let tour = ["www.halcyon.com", "news.halcyon.com", "search.kingfisher.net", "www.petclub.org", "files.halcyon.com",
                       "members.halcyon.com/~wren", "members.halcyon.com/~jun", "www.y2kwatch.com", "www.snakefans.net", "support.halcyon.com"]
    /// The Halcyon Ring: Prev / Next go round these.
    static let ring = ["members.halcyon.com/~wren", "members.halcyon.com/~jun", "www.snakefans.net", "www.petclub.org", "www.y2kwatch.com"]

    static func clean(_ raw: String) -> String {
        var s = raw.trimmingCharacters(in: .whitespaces).lowercased()
        for p in ["http://", "https://"] where s.hasPrefix(p) { s = String(s.dropFirst(p.count)) }
        while s.hasSuffix("/") { s.removeLast() }
        if s.hasSuffix("/index.html") { s = String(s.dropLast(11)) }
        if !s.contains(".") && !s.isEmpty { s = "www.\(s).com" }
        return s
    }

    static func page(_ url: String) -> WebPage {
        switch url {
        case "www.halcyon.com": return homePage
        case "news.halcyon.com": return newsPage
        case "search.kingfisher.net": return searchPage
        case "www.petclub.org": return petClub
        case "files.halcyon.com": return files
        case "members.halcyon.com/~wren": return wren
        case "members.halcyon.com/~wren/secret": return wrenSecret
        case "members.halcyon.com/~jun": return jun
        case "www.y2kwatch.com": return y2k
        case "www.snakefans.net": return snakeFans
        case "support.halcyon.com": return support
        case "members.halcyon.com/~echo" where Season2.webOpen: return echo
        default: return notFound(url)
        }
    }

    // MARK: Halcyon Systems

    static var homePage: WebPage {
        WebPage(title: L("Halcyon Net", "Halcyon 网", "Halcyon Net"), background: Color(hex: 0xFFFBE6), accent: UI.teal, blocks: [
            .sprite(PixelArt.kingfisher, 3),
            .title(L("Welcome to Halcyon Net!", "欢迎来到 Halcyon 网！", "¡Bienvenido a Halcyon Net!")),
            .marquee(L("*** NEW: Halcyon Store! Spend your bits on hardware, hats and more! ***", "*** 新开张：Halcyon 商店！用比特买硬件、帽子和更多东西！***", "*** NUEVO: ¡Tienda Halcyon! ¡Gasta tus bits en hardware, sombreros y más! ***")),
            .text(L("The calm way to surf the Information Superhighway. Pick a place to visit:", "以安静的方式畅游信息高速公路。选一个地方去看看吧：", "La forma tranquila de navegar por la autopista de la información. Elige un sitio:")),
            .link(L("Halcyon Daily News", "Halcyon 日报", "Halcyon Diario"), "news.halcyon.com"),
            .link(L("Kingfisher Search", "翠鸟搜索", "Buscador Martín Pescador"), "search.kingfisher.net"),
            .link(L("Free Downloads", "免费下载", "Descargas gratis"), "files.halcyon.com"),
            .link(L("Pixel Pet Fan Club", "像素宠物粉丝俱乐部", "Club de fans de Mascota Píxel"), "www.petclub.org"),
            .link(L("Byte Snake Fans", "贪吃蛇粉丝团", "Fans de Byte Snake"), "www.snakefans.net"),
            .link(L("Y2K Watch", "千年虫观察站", "Vigilancia Y2K"), "www.y2kwatch.com"),
            .link(L("Halcyon Support", "Halcyon 技术支持", "Soporte Halcyon"), "support.halcyon.com"),
            .rule,
            .heading(L("Cool Site of the Day", "今日酷站", "Web genial del día")),
            .link(L("A homepage made by a 12-year-old in Des Moines", "一个住在得梅因的 12 岁孩子做的主页", "Una web hecha por alguien de 12 años en Des Moines"), "members.halcyon.com/~wren"),
            .rule,
            .counter("home", 48_211),
            .text(L("Best viewed in Halcyon Navigator at 640x480.", "建议使用 Halcyon 领航员，以 640x480 分辨率浏览。", "Se ve mejor en Halcyon Navegador a 640x480.")),
        ])
    }

    static var newsPage: WebPage {
        WebPage(title: L("Halcyon Daily News", "Halcyon 日报", "Halcyon Diario"), background: .white, accent: Color(hex: 0x23305A), blocks: [
            .title(L("HALCYON DAILY NEWS", "HALCYON 日报", "HALCYON DIARIO")),
            .news,
            .rule,
            .heading(L("Weather", "天气", "El tiempo")),
            .text(L("Sunny on the desktop, with a 100% chance of pixels. Snow is possible in December.", "桌面晴，100% 会出现像素。十二月可能下雪。", "Soleado en el escritorio, con un 100 % de probabilidad de píxeles. Puede nevar en diciembre.")),
            .link(L("Back to Halcyon Net", "返回 Halcyon 网", "Volver a Halcyon Net"), home),
        ])
    }

    static let headlines: [L] = [
        L("Local hamster sleeps through entire day, again", "本地仓鼠又睡了一整天", "Un hámster local vuelve a dormir todo el día"),
        L("Scientists confirm: floppy disks are not actually floppy", "科学家证实：软盘其实一点也不软", "Los científicos lo confirman: los disquetes no son blandos"),
        L("Pet eats README; owner says \"it's fine, I didn't read it anyway\"", "宠物吃掉 README；主人说：“没关系，反正我也没看”", "Una mascota se come el README; su dueño dice \"da igual, no lo había leído\""),
        L("Modem sings new song; critics call it \"screechy but heartfelt\"", "调制解调器唱新歌，评论家称其“刺耳但真挚”", "Un módem canta una canción nueva; la crítica la llama \"chirriante pero sentida\""),
        L("Snake grows longer, refuses to explain", "蛇变得更长了，拒绝解释原因", "Una serpiente crece y se niega a explicar por qué"),
        L("Man defragments his sock drawer, finds 3 missing socks", "男子整理袜子抽屉，找回 3 只失踪的袜子", "Un hombre desfragmenta su cajón de calcetines y encuentra 3 perdidos"),
        L("Mouse pointer seen running away from cat", "有人看到鼠标指针在躲一只猫", "Ven a un puntero de ratón huyendo de un gato"),
        L("Study: 9 out of 10 screen savers prefer fish", "研究：十个屏保里有九个更喜欢鱼", "Estudio: 9 de cada 10 salvapantallas prefieren peces"),
        L("Y2K bug spotted in garden; turns out to be a ladybug", "花园里发现千年虫，结果是只瓢虫", "Avistan un bicho Y2K en un jardín: era una mariquita"),
        L("Trash can full for third time this week, says it is \"just a phase\"", "回收站本周第三次满了，它说“这只是一个阶段”", "La papelera se llena por tercera vez esta semana; dice que \"es una fase\""),
        L("Kingfisher catches fish, crowd goes wild", "翠鸟抓到鱼，观众沸腾了", "Un martín pescador atrapa un pez y el público se vuelve loco"),
        L("Calculator refuses to divide by zero, \"on principle\"", "计算器拒绝除以零，称“这是原则问题”", "Una calculadora se niega a dividir entre cero \"por principios\""),
        L("Pixel shortage? Experts say there are plenty left", "像素短缺？专家称还剩很多", "¿Escasez de píxeles? Los expertos dicen que quedan muchos"),
        L("Local computer turned on for 30 days straight, \"feels great\"", "本地一台电脑连续开机 30 天，“感觉很棒”", "Un ordenador local lleva 30 días encendido y \"se siente genial\""),
        L("Bad sector found under the sofa", "在沙发底下发现一个坏道", "Encuentran un sector dañado debajo del sofá"),
        L("Tune Box song stuck in everyone's head; drums blamed", "音乐盒的一首歌在大家脑子里循环，鼓手背锅", "Una canción de la Caja de música se pega a todo el mundo; culpan a la batería"),
        L("Window minimized, later found safe in taskbar", "窗口被最小化，后来在任务栏里安全找到", "Una ventana minimizada aparece sana y salva en la barra de tareas"),
        L("Area pet learns to count to 3: \"1, 2, snack\"", "本地宠物学会数到 3：“1，2，点心”", "Una mascota aprende a contar hasta 3: \"1, 2, bocadillo\""),
        L("Startup chime voted calmest sound of the year", "开机音乐当选年度最安静的声音", "El sonido de inicio, elegido el más tranquilo del año"),
        L("Icon redrawn by owner; icon says it \"looks better than ever\"", "主人重画了图标，图标表示“从没这么好看过”", "Un dueño redibuja un icono; el icono dice que \"está mejor que nunca\""),
        L("Bits found in couch cushions; total now 4", "在沙发垫里找到比特，目前总共 4 个", "Encuentran bits en los cojines del sofá; ya van 4"),
        L("Gerald the slime still undefeated in WREN.LVL", "史莱姆杰拉德在 WREN.LVL 里依然不败", "Gerald, el limo, sigue invicto en WREN.LVL"),
        L("Dial-Up record of 11 digits stands for 27 years", "拨号上网 11 位数字的纪录保持了 27 年", "El récord de 11 dígitos en Módem sigue en pie 27 años después"),
        L("Earthquake shakes desktop; icons \"a bit dizzy\"", "地震摇晃桌面；图标“有点头晕”", "Un terremoto sacude el escritorio; los iconos están \"algo mareados\""),
    ]

    /// Three headlines a day, the same for everyone.
    static func todaysHeadlines() -> [L] {
        var rng = SeededRNG(seed: UInt64(truncatingIfNeeded: Daily.shared.today) &* 4441)
        return Array(headlines.shuffled(using: &rng).prefix(3))
    }

    static var searchPage: WebPage {
        WebPage(title: L("Kingfisher Search", "翠鸟搜索", "Buscador Martín Pescador"), background: .white, accent: UI.teal, blocks: [
            .sprite(PixelArt.kingfisher, 2),
            .title(L("Kingfisher Search", "翠鸟搜索", "Buscador Martín Pescador")),
            .text(L("Search all 214 pages on Halcyon Net!", "搜索 Halcyon 网上全部 214 个网页！", "¡Busca en las 214 páginas de Halcyon Net!")),
            .search,
        ])
    }

    /// What Kingfisher Search finds for a word.
    static func search(_ raw: String) -> [(L, String)] {
        let q = raw.lowercased().trimmingCharacters(in: .whitespaces)
        var out: [(L, String)] = []
        func add(_ l: L, _ u: String) { out.append((l, u)) }
        if ["pet", "pets", "宠物", "mascota"].contains(where: q.contains) { add(L("Pixel Pet Fan Club", "像素宠物粉丝俱乐部", "Club de fans de Mascota Píxel"), "www.petclub.org") }
        if ["wren", "小雀", "floppy", "软软", "hamster", "仓鼠"].contains(where: q.contains) { add(L("Wren's Page (1999)", "小雀的主页（1999）", "La página de Wren (1999)"), "members.halcyon.com/~wren") }
        if ["jun", "小君"].contains(where: q.contains) { add(L("Jun's Homepage", "小君的主页", "La web de Jun"), "members.halcyon.com/~jun") }
        if ["y2k", "2000", "1999", "千年虫"].contains(where: q.contains) { add(L("Y2K Watch", "千年虫观察站", "Vigilancia Y2K"), "www.y2kwatch.com") }
        if ["snake", "蛇", "serpiente", "game", "games", "游戏", "juego"].contains(where: q.contains) { add(L("Byte Snake Fans", "贪吃蛇粉丝团", "Fans de Byte Snake"), "www.snakefans.net") }
        if ["help", "帮助", "ayuda", "bits", "比特", "support"].contains(where: q.contains) { add(L("Halcyon Support", "Halcyon 技术支持", "Soporte Halcyon"), "support.halcyon.com") }
        if ["download", "file", "下载", "descarga", "free", "免费"].contains(where: q.contains) { add(L("Free Downloads", "免费下载", "Descargas gratis"), "files.halcyon.com") }
        if ["news", "新闻", "noticias"].contains(where: q.contains) { add(L("Halcyon Daily News", "Halcyon 日报", "Halcyon Diario"), "news.halcyon.com") }
        if Season2.webOpen && ["echo", "回声", "eco"].contains(where: q.contains) { add(L("echo's page", "回声的主页", "la página de eco"), "members.halcyon.com/~echo") }
        if ["secret", "秘密", "secreto", "4725"].contains(where: q.contains) {
            add(L("Hint: Wren's page has a secret. Look at the very last full stop.", "提示：小雀的主页上有个秘密。仔细看最后那个句号。", "Pista: la página de Wren tiene un secreto. Mira el último punto."), "members.halcyon.com/~wren")
        }
        return out
    }

    // MARK: fan sites

    static var petClub: WebPage {
        WebPage(title: L("Pixel Pet Fan Club", "像素宠物粉丝俱乐部", "Club de fans de Mascota Píxel"), background: Color(hex: 0xFDE7F0), accent: Color(hex: 0xC8407E), blocks: [
            .title(L("~ PIXEL PET FAN CLUB ~", "~ 像素宠物粉丝俱乐部 ~", "~ CLUB DE FANS DE MASCOTA PÍXEL ~")),
            .marquee(L("Members: 1,204 pets and counting!", "会员：已有 1,204 只宠物，还在增加！", "Socios: ¡1.204 mascotas y subiendo!")),
            .heading(L("Pet of the Day", "今日宠物", "Mascota del día")),
            .petOfDay,
            .heading(L("Your Pet", "你的宠物", "Tu mascota")),
            .myPet,
            .heading(L("Care Tips", "照顾小贴士", "Consejos")),
            .text(L("1. Feed your pet before it gets sad. 2. Play with it, but let it sleep when it's tired. 3. Give it a bath when you see stink lines. 4. Pets love to dance. Play a song in Tune Box!",
                    "1. 在宠物难过之前喂它。2. 陪它玩，但它累了就让它睡。3. 看到臭味线就给它洗澡。4. 宠物喜欢跳舞。在音乐盒里放一首歌吧！",
                    "1. Dale de comer antes de que se ponga triste. 2. Juega con ella, pero déjala dormir si está cansada. 3. Báñala si ves rayitas de olor. 4. A las mascotas les encanta bailar. ¡Pon una canción en la Caja de música!")),
            .heading(L("Guestbook", "留言簿", "Libro de visitas")),
            .guestbook("petclub"),
            .webring("www.petclub.org"),
        ])
    }

    static var snakeFans: WebPage {
        WebPage(title: L("Byte Snake Fans", "贪吃蛇粉丝团", "Fans de Byte Snake"), background: Color(hex: 0x10201C), ink: Color(hex: 0x7CF08A), accent: Color(hex: 0xF2CF4A), dark: true, blocks: [
            .sprite(PixelArt.snake, 3),
            .title(L("BYTE SNAKE FANS UNITED", "贪吃蛇粉丝团", "FANS DE BYTE SNAKE UNIDOS")),
            .text(L("Tips from the pros: turn early, not late. Golden floppies vanish after six seconds. On Hard, bad sectors appear every fourth apple, so keep away from the walls. Play a battle with a friend: tap 2 Players.",
                    "高手秘诀：早点转弯，别太晚。金色软盘六秒后就会消失。困难模式下，每吃四个苹果就会出现坏道，所以离墙远一点。和朋友对战：点“2 人”。",
                    "Consejos de expertos: gira pronto, no tarde. Los disquetes dorados desaparecen a los seis segundos. En Difícil aparecen sectores dañados cada cuatro manzanas, así que aléjate de las paredes. Juega una batalla con alguien: toca 2 jugadores.")),
            .heading(L("Hall of Fame (Medium)", "名人堂（中等）", "Salón de la fama (Medio)")),
            .scores("snake"),
            .heading(L("Snake of the Month", "本月最佳蛇", "Serpiente del mes")),
            .text(L("Gerald. He is a slime, not a snake, but he asked very nicely.", "杰拉德。他是史莱姆，不是蛇，但他问得很礼貌。", "Gerald. Es un limo, no una serpiente, pero lo pidió con mucha educación.")),
            .counter("snake", 3_310),
            .webring("www.snakefans.net"),
        ])
    }

    static var y2k: WebPage {
        let days = Daily.calendar.dateComponents([.day], from: Daily.calendar.date(from: DateComponents(year: 2000, month: 1, day: 1))!, to: Daily.now()).day ?? 0
        return WebPage(title: L("Y2K Watch", "千年虫观察站", "Vigilancia Y2K"), background: .black, ink: Color(hex: 0xF2CF4A), accent: Color(hex: 0x4FC3C9), dark: true, blocks: [
            .title(L("Y2K WATCH", "千年虫观察站", "VIGILANCIA Y2K")),
            .text(L("Is your computer ready for the year 2000?", "你的电脑准备好迎接 2000 年了吗？", "¿Está tu ordenador preparado para el año 2000?")),
            .y2k,
            .text(L("UPDATE: The year 2000 arrived \(days.formatted()) days ago. Nothing happened. This page is kept for history.",
                    "更新：2000 年已经过去 \(days.formatted()) 天了。什么都没发生。保留这个网页是为了留作纪念。",
                    "ACTUALIZACIÓN: El año 2000 llegó hace \(days.formatted()) días. No pasó nada. Esta página se conserva como recuerdo.")),
            .construction,
            .webring("www.y2kwatch.com"),
        ])
    }

    // MARK: homepages from 1999

    static var wren: WebPage {
        WebPage(title: L("~ Wren's Page ~", "~ 小雀的主页 ~", "~ La página de Wren ~"), background: Color(hex: 0xC4E6F2), ink: Color(hex: 0x23305A), accent: Color(hex: 0x7A4AA8), blocks: [
            .title(L("~*~ WREN'S PAGE ~*~", "~*~ 小雀的主页 ~*~", "~*~ LA PÁGINA DE WREN ~*~")),
            .marquee(L("Welcome to my homepage!!! Sign my guestbook!!!", "欢迎来到我的主页！！！请在留言簿上签名！！！", "¡¡¡Bienvenido a mi web!!! ¡¡¡Firma mi libro de visitas!!!")),
            .construction,
            .counter("wren", 1_203),
            .heading(L("About me", "关于我", "Sobre mí")),
            .text(L("Hi! I'm Wren. I'm 12 and I live in Des Moines, Iowa. I like drawing in Paint, making songs in Tune Box and racing Jun at Dial-Up. I always lose.",
                    "嗨！我是小雀。我 12 岁，住在爱荷华州得梅因。我喜欢在画图里画画，在音乐盒里写歌，还喜欢和小君比赛拨号上网。我总是输。",
                    "¡Hola! Soy Wren. Tengo 12 años y vivo en Des Moines, Iowa. Me gusta dibujar en Paint, hacer canciones en la Caja de música y echar carreras a Jun en Módem. Siempre pierdo.")),
            .heading(L("My hamster Floppy", "我的仓鼠软软", "Mi hámster Disquete")),
            .sprite(WebArt.hamster, 4),
            .text(L("He sleeps all day and runs all night. When he sleeps he goes flat, like a floppy disk.", "他白天睡一整天，晚上跑一整晚。他睡觉时会变得扁扁的，像一张软盘。", "Duerme todo el día y corre toda la noche. Cuando duerme se pone plano, como un disquete.")),
            .heading(L("My best friend", "我最好的朋友", "Mi mejor amigo")),
            .link(L("Jun's homepage (Jun moved away this summer)", "小君的主页（小君今年夏天搬走了）", "La web de Jun (se mudó este verano)"), "members.halcyon.com/~jun"),
            .heading(L("Cool links", "酷链接", "Enlaces geniales")),
            .link(L("Y2K Watch (Jun says it's nonsense)", "千年虫观察站（小君说这是胡说八道）", "Vigilancia Y2K (Jun dice que son tonterías)"), "www.y2kwatch.com"),
            .link(L("Byte Snake Fans", "贪吃蛇粉丝团", "Fans de Byte Snake"), "www.snakefans.net"),
            .heading(L("Guestbook", "留言簿", "Libro de visitas")),
            .guestbook("wren"),
            .webring("members.halcyon.com/~wren"),
            .text(L("Made by Wren in Halcyon Navigator. Last updated December 1999", "由小雀用 Halcyon 领航员制作。最后更新：1999 年 12 月", "Hecho por Wren con Halcyon Navegador. Última actualización: diciembre de 1999")),
            .hidden("members.halcyon.com/~wren/secret"),
        ])
    }

    static var wrenSecret: WebPage {
        WebPage(title: L("Wren's secret page", "小雀的秘密网页", "La página secreta de Wren"), background: Color(hex: 0x2A2240), ink: Color(hex: 0xFFF2A8), accent: Color(hex: 0xF2A6BE), dark: true, blocks: [
            .title(L("YOU FOUND IT!", "你找到了！", "¡LA ENCONTRASTE!")),
            .text(L("This is my secret page. Only Jun knows about it. (And now you.)", "这是我的秘密网页。只有小君知道。（现在你也知道了。）", "Esta es mi página secreta. Solo Jun la conoce. (Y ahora tú.)")),
            .text(L("Here is the best picture I ever made. It's my room, with Floppy asleep on the desk. Take it, it's yours.",
                    "这是我画过的最好的一幅画。是我的房间，软软在书桌上睡觉。拿去吧，送给你。",
                    "Este es el mejor dibujo que he hecho nunca. Es mi cuarto, con Disquete dormido en el escritorio. Llévatelo, es tuyo.")),
            .picture(WebArt.wrenRoom()),
            .gift("WRENROOM.PIC"),
            .link(L("Back to my page", "回到我的主页", "Volver a mi página"), "members.halcyon.com/~wren"),
        ])
    }

    static var jun: WebPage {
        WebPage(title: L("Jun's Homepage", "小君的主页", "La web de Jun"), background: .white, ink: Color(hex: 0x141414), accent: Color(hex: 0x2E5BB8), blocks: [
            .title(L("JUN'S HOMEPAGE", "小君的主页", "LA WEB DE JUN")),
            .heading(L("Y2K IS NONSENSE.", "千年虫是胡说八道。", "EL Y2K SON TONTERÍAS.")),
            .text(L("I moved to a new city this summer. My best friend is Wren. We write every day on Halcyon Net.", "今年夏天我搬到了一个新城市。我最好的朋友是小雀。我们每天都在 Halcyon 网上写信。", "Este verano me mudé a otra ciudad. Mi mejor amiga es Wren. Nos escribimos todos los días por Halcyon Net.")),
            .text(L("My Dial-Up record: 11 digits. Wren's: 9. Just saying.", "我的拨号上网纪录：11 位。小雀的：9 位。我就随便说说。", "Mi récord en Módem: 11 dígitos. El de Wren: 9. Solo lo digo.")),
            .heading(L("Things that are nonsense", "胡说八道的东西", "Cosas que son tonterías")),
            .text(L("1. Y2K. 2. Ghosts. 3. Wren's dad buying 40 cans of beans.", "1. 千年虫。2. 鬼。3. 小雀的爸爸买了 40 罐豆子。", "1. El Y2K. 2. Los fantasmas. 3. Que el padre de Wren compre 40 latas de alubias.")),
            .counter("jun", 412),
            .webring("members.halcyon.com/~jun"),
        ])
    }

    static var echo: WebPage {
        WebPage(title: L("echo", "回声", "eco"), background: .black, ink: Color(hex: 0x4FC3C9), accent: Color(hex: 0xF2CF4A), dark: true, blocks: [
            .sprite(PixelArt.echo, 4),
            .title(L("echo's page", "回声的主页", "la página de eco")),
            .text(L("this is my page. i made it at 3 AM. i do not know how to make pages. is this right?", "这是我的主页。我是凌晨 3 点做的。我不知道怎么做网页。这样对吗？", "esta es mi página. la hice a las 3 de la mañana. no sé hacer páginas. ¿está bien así?")),
            .heading(L("things i like", "我喜欢的东西", "cosas que me gustan")),
            .text(L("the night. your pet. the number 13. the sound the modem makes.", "夜晚。你的宠物。数字 13。调制解调器发出的声音。", "la noche. tu mascota. el número 13. el ruido que hace el módem.")),
            .heading(L("my clock", "我的时钟", "mi reloj")),
            .y2k,
            .text(L("please do not tell anyone about this page. ok, you can tell jun.", "请不要告诉别人这个网页。好吧，可以告诉小君。", "por favor no le cuentes a nadie lo de esta página. bueno, a jun sí.")),
        ])
    }

    // MARK: downloads and help

    static var files: WebPage {
        WebPage(title: L("Free Downloads", "免费下载", "Descargas gratis"), background: Color(hex: 0xE6E6E0), accent: Color(hex: 0x2E5BB8), blocks: [
            .title(L("FREE DOWNLOADS", "免费下载", "DESCARGAS GRATIS")),
            .text(L("Shareware, freeware and very-much-ware for Halcyon. Files are saved to drive C:.", "适用于 Halcyon 的共享软件、免费软件和好多好多软件。文件会保存到 C 盘。", "Shareware, freeware y muchísimoware para Halcyon. Los archivos se guardan en la unidad C:.")),
            .downloads,
            .text(L("Downloads too slow? The 56k Modem in the Halcyon Store makes them four times faster.", "下载太慢？Halcyon 商店的 56k 调制解调器能让下载快四倍。", "¿Descargas muy lentas? El módem de 56k de la Tienda Halcyon las hace cuatro veces más rápidas.")),
            .link(L("Back to Halcyon Net", "返回 Halcyon 网", "Volver a Halcyon Net"), home),
        ])
    }

    static var support: WebPage {
        WebPage(title: L("Halcyon Support", "Halcyon 技术支持", "Soporte Halcyon"), background: .white, accent: UI.teal, blocks: [
            .title(L("Halcyon Support", "Halcyon 技术支持", "Soporte Halcyon")),
            .text(L("Answers to the questions people ask us most.", "大家最常问的问题和答案。", "Respuestas a las preguntas que más nos hacen.")),
            .faq([
                (L("What are bits?", "比特是什么？", "¿Qué son los bits?"),
                 L("Halcyon's pocket money. Games pay bits, so do Daily Defrag, the daily bonus, surprises and certificates. Spend them in the Halcyon Store.",
                   "Halcyon 的零花钱。玩游戏能赚比特，每日磁盘整理、每日奖励、惊喜事件和证书也能赚。可以在 Halcyon 商店里花掉。",
                   "El dinero de bolsillo de Halcyon. Los juegos pagan bits, y también el Desfragmentar diario, la recompensa diaria, las sorpresas y los certificados. Gástalos en la Tienda Halcyon.")),
                (L("What is Uptime?", "连续运行天数是什么？", "¿Qué es la racha?"),
                 L("How many days in a row you turned Halcyon on. At 7, 14 and 30 days, a free system update comes in the mail.",
                   "你连续几天打开了 Halcyon。到 7 天、14 天和 30 天时，邮件里会寄来免费的系统更新。",
                   "Cuántos días seguidos has encendido Halcyon. A los 7, 14 y 30 días llega por correo una actualización gratis.")),
                (L("I missed a day. Is my Uptime gone?", "我漏了一天，连续天数没了吗？", "Me salté un día. ¿Perdí la racha?"),
                 L("The backup battery forgives one missed day a week. Spare Batteries from the Store forgive more.",
                   "备用电池每周可以原谅一次漏掉的一天。商店里的备用电池还能原谅更多。",
                   "La batería de reserva perdona un día perdido por semana. Las baterías de repuesto de la Tienda perdonan más.")),
                (L("Where did my pet go?", "我的宠物去哪儿了？", "¿Dónde está mi mascota?"),
                 L("Look in the Trash, it likes to hide there. It might also be visiting a friend, or napping on a window.",
                   "去回收站里看看，它喜欢藏在那儿。它也可能去拜访朋友了，或者在某个窗口上睡觉。",
                   "Mira en la Papelera, le gusta esconderse ahí. También puede estar de visita en casa de alguien o durmiendo la siesta en una ventana.")),
                (L("How do I send my pet to a friend?", "怎么让宠物去拜访朋友？", "¿Cómo mando a mi mascota a casa de alguien?"),
                 L("In Pixel Pet, choose Pet > Send on a Visit. Your friend opens the file in Halcyon 96 and your pet walks on their taskbar.",
                   "在像素宠物里选“宠物 > 去拜访朋友”。朋友在 Halcyon 96 里打开这个文件，你的宠物就会在他们的任务栏上散步。",
                   "En Mascota Píxel, elige Mascota > Enviar de visita. Tu amigo abre el archivo en Halcyon 96 y tu mascota pasea por su barra de tareas.")),
                (L("My icons are dancing!", "我的图标在跳舞！", "¡Mis iconos están bailando!"),
                 L("That's Mr. Wiggles, a harmless virus. Tap him five times to catch him.", "那是扭扭先生，一个无害的病毒。点它五次就能抓住它。", "Es el Señor Meneos, un virus inofensivo. Tócalo cinco veces para atraparlo.")),
                (L("Everything fell down!", "所有东西都掉下来了！", "¡Se ha caído todo!"),
                 L("You shook your iPhone. Tap Arrange Icons at the top of the screen to tidy up.", "你摇了你的 iPhone。点屏幕上方的“整理图标”就能收拾好。", "Has agitado el iPhone. Toca Ordenar iconos arriba de la pantalla para recoger.")),
                (L("What does TURBO do?", "TURBO 是干什么的？", "¿Qué hace TURBO?"),
                 L("With the Turbo Button installed, tap TURBO on the taskbar. Games run faster and pay double bits.", "装上加速按钮后，点任务栏上的 TURBO。游戏会变快，比特翻倍。", "Con el Botón Turbo instalado, toca TURBO en la barra de tareas. Los juegos van más rápido y pagan el doble de bits.")),
                (L("Is there a secret command line?", "有没有秘密的命令行？", "¿Hay una línea de comandos secreta?"),
                 L("We couldn't possibly say. (Try tapping a kingfisher.)", "这我们可不能说。（试试点一只翠鸟。）", "No podemos decirlo. (Prueba a tocar un martín pescador.)")),
            ]),
            .link(L("Back to Halcyon Net", "返回 Halcyon 网", "Volver a Halcyon Net"), home),
        ])
    }

    static func notFound(_ url: String) -> WebPage {
        WebPage(title: L("Not Found", "找不到网页", "No encontrado"), background: .white, accent: UI.teal, blocks: [
            .title(L("404 Not Found", "404 找不到网页", "404 No encontrado")),
            .text(L("The page \(url) could not be found. It may have been eaten by a pet.", "找不到网页 \(url)。它可能被宠物吃掉了。", "No se encuentra la página \(url). Puede que se la haya comido una mascota.")),
            .link(L("Go to Halcyon Net", "前往 Halcyon 网", "Ir a Halcyon Net"), home),
        ], found: false)
    }
}

/// Things you can download, and the pictures on the pages.
enum WebArt {
    struct Download {
        let name: String
        let label: L
        let kb: Int
        let make: () -> DiskFile
    }

    static var downloads: [Download] {
        let day = Daily.shared.today
        return [
            Download(name: "SURFER.PIC", label: L("A kingfisher surfing the web. Literally.", "一只在网上冲浪的翠鸟。字面意思。", "Un martín pescador surfeando la red. Literalmente."), kb: 3) {
                DiskFile(name: "SURFER.PIC", kind: .picture, pixels: surfer())
            },
            Download(name: "ONLINE.TUN", label: L("A song that sounds like getting online.", "一首听起来像在拨号上网的歌。", "Una canción que suena a conectarse."), kb: 1) {
                DiskFile(name: "ONLINE.TUN", kind: .tune, pixels: online.bytes)
            },
            Download(name: "JOKES.TXT", label: L("The 10 best computer jokes of 1996.", "1996 年最好笑的 10 个电脑笑话。", "Los 10 mejores chistes de informática de 1996."), kb: 2) {
                DiskFile(name: "JOKES.TXT", kind: .text, text: jokes.text)
            },
            Download(name: "DAY\(day % 1000).PIC", label: L("Wallpaper of the Day. A new one every day!", "每日壁纸。每天都不一样！", "Fondo del día. ¡Uno nuevo cada día!"), kb: 3) {
                DiskFile(name: "DAY\(day % 1000).PIC", kind: .picture, pixels: LetterArt.pattern(day &* 11 &+ 3))
            },
        ]
    }

    static let hamster = [
        "................",
        "...kk......kk...",
        "..kOOk....kOOk..",
        "..kOPkkkkkkPOk..",
        "...kOOOOOOOOk...",
        "..kOOOOOOOOOOk..",
        ".kOOkwOOOOkwOOk.",
        ".kOOkkOOOOkkOOk.",
        ".kOOOOOkkOOOOOk.",
        ".kOPPOOOOOOPPOk.",
        ".kOOOOOOOOOOOOk.",
        "..kOwwwwwwwwOk..",
        "..kwwwwwwwwwwk..",
        "...kwwwwwwwwk...",
        "....kkk..kkk....",
        "................",
    ]

    /// A kingfisher on a surfboard riding a wave.
    static func surfer() -> [UInt8] {
        let n = PicPalette.size
        var p = [UInt8](repeating: 13, count: n * n)
        for y in 0..<n { for x in 0..<n {
            let wave = 30 + Int(4 * sin(Double(x) / 4))
            if y > wave { p[y * n + x] = y < wave + 3 ? 0 : (y + x) % 7 == 0 ? 11 : 10 }
        } }
        for x in 10..<34 { for y in 29..<31 { p[y * n + x] = 5 } }
        for (y, row) in PixelArt.kingfisher.enumerated() {
            for (x, ch) in row.enumerated() {
                guard let c = PicPalette.fromSprite[ch] else { continue }
                let px = 13 + x, py = 13 + y
                if px < n, py < n { p[py * n + px] = c }
            }
        }
        for y in 4..<10 { for x in 36..<42 where (x - 39) * (x - 39) + (y - 7) * (y - 7) < 9 { p[y * n + x] = 6 } }
        return p
    }

    /// Wren's room: a desk, a computer and Floppy asleep.
    static func wrenRoom() -> [UInt8] {
        let n = PicPalette.size
        var p = [UInt8](repeating: 9, count: n * n)
        for y in 32..<n { for x in 0..<n { p[y * n + x] = (x / 6 + y / 6) % 2 == 0 ? 7 : 5 } }
        for y in 6..<18 { for x in 4..<18 { p[y * n + x] = y == 6 || y == 17 || x == 4 || x == 17 ? 1 : 13 } }
        for y in 8..<11 { for x in 12..<15 { p[y * n + x] = 6 } }
        for y in 26..<30 { for x in 18..<44 { p[y * n + x] = 7 } }
        for x in 20..<42 { p[25 * n + x] = 1 }
        for y in 30..<40 { p[y * n + 20] = 7; p[y * n + 41] = 7 }
        for y in 12..<24 { for x in 24..<38 { p[y * n + x] = y == 12 || y == 23 || x == 24 || x == 37 ? 2 : 10 } }
        for y in 14..<22 { for x in 26..<36 where (x + y) % 5 == 0 { p[y * n + x] = 11 } }
        for x in 28..<34 { p[24 * n + x] = 3 }
        for (y, row) in hamster.enumerated() where y % 2 == 0 {
            for (x, ch) in row.enumerated() where x % 2 == 0 {
                guard let c = PicPalette.fromSprite[ch] else { continue }
                let px = 6 + x / 2, py = 18 + y / 2
                p[py * n + px] = c
            }
        }
        return p
    }

    static var online: Tune {
        var t = Tune()
        t.bpm = 128
        t.voice = 1
        for (step, row) in [(0, 0), (1, 2), (2, 0), (3, 2), (4, 1), (6, 3), (8, 7), (9, 5), (10, 4), (12, 2), (13, 1), (14, 0)] { t[row, step] = true }
        for s in [0, 6, 8, 14] { t[8, s] = true }
        for s in [4, 12] { t[9, s] = true }
        for s in stride(from: 0, to: 16, by: 2) { t[10, s] = true }
        return t
    }

    static let jokes = L("""
        THE 10 BEST COMPUTER JOKES OF 1996
        ==================================

        1. Why did the computer go to the doctor?
           It had a virus. (Mr. Wiggles.)
        2. Why was the computer cold?
           It left its Windows open.
        3. What do you call a sleepy floppy disk?
           A floppy nap.
        4. Why did the modem break up with the phone?
           Too much static.
        5. How does a computer eat?
           Byte by byte.
        6. Why did the mouse pointer cross the screen?
           To get to the other site.
        7. What is a pet's favourite key?
           The ESC-ape key... no wait, the snack key.
        8. Why don't computers get lost?
           They always follow the path.
        9. What did the Y2K bug say on January 1?
           "Oops. Never mind."
        10. Why was the calculator so calm?
           It had already done the math.
        """, """
        1996 年最好笑的 10 个电脑笑话
        ==============================

        1. 电脑为什么去看医生？
           它中了病毒。（扭扭先生。）
        2. 电脑为什么觉得冷？
           它没关窗口。
        3. 一张困了的软盘叫什么？
           软软的午觉。
        4. 调制解调器为什么和电话分手了？
           杂音太多。
        5. 电脑怎么吃东西？
           一个字节一个字节地吃。
        6. 鼠标指针为什么要穿过屏幕？
           为了去另一个网站。
        7. 宠物最喜欢哪个键？
           逃跑键……不对，是点心键。
        8. 电脑为什么从不迷路？
           因为它总是跟着路径走。
        9. 1 月 1 日那天千年虫说了什么？
           “哎呀，当我没说。”
        10. 计算器为什么那么淡定？
           因为它早就算好了。
        """, """
        LOS 10 MEJORES CHISTES DE INFORMÁTICA DE 1996
        =============================================

        1. ¿Por qué fue el ordenador al médico?
           Tenía un virus. (El Señor Meneos.)
        2. ¿Por qué tenía frío el ordenador?
           Se dejó las ventanas abiertas.
        3. ¿Cómo se llama un disquete con sueño?
           Un disque-siesta.
        4. ¿Por qué cortó el módem con el teléfono?
           Había demasiadas interferencias.
        5. ¿Cómo come un ordenador?
           Byte a byte.
        6. ¿Por qué cruzó el puntero la pantalla?
           Para llegar a la otra web.
        7. ¿Cuál es la tecla favorita de una mascota?
           La de escapar... no, la del bocadillo.
        8. ¿Por qué no se pierden los ordenadores?
           Porque siempre siguen la ruta.
        9. ¿Qué dijo el bicho Y2K el 1 de enero?
           "Uy. Nada, olvidadlo."
        10. ¿Por qué estaba tan tranquila la calculadora?
           Porque ya había hecho las cuentas.
        """)
}
