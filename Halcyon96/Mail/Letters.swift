import Foundation

/// The same words in each language Halcyon speaks.
struct L {
    let en: String, zh: String, es: String
    init(_ en: String, _ zh: String, _ es: String) { self.en = en; self.zh = zh; self.es = es }
    var text: String {
        switch Lang.current {
        case .en: en
        case .zh: zh
        case .es: es
        }
    }
}

/// Something attached to a letter.
enum Gift {
    case picture(String, () -> [UInt8])
    case tune(String, () -> Tune)
    case level(String, () -> QuestLevel)
    case hat(Int)
    case edition(Edition)
    case snack
    /// A text file for Notepad.
    case text(String, L)
    case bits(Int)
}

struct Letter {
    enum From { case halcyon, wren, daily, echo, unknown, jun, gary, weekly }
    let id: String
    let from: From
    let subject: L
    let body: L
    var gifts: [Gift] = []
    /// Locked letters show `body` until the code is typed, then `secret` and the gifts.
    var code: String?
    var secret: L?

    var sender: String {
        switch from {
        case .halcyon: "Halcyon Systems"
        case .wren: L("Wren", "小雀", "Wren").text
        case .daily: L("Halcyon Daily", "Halcyon 日报", "Halcyon Diario").text
        case .echo: L("Echo", "回声", "Eco").text
        case .unknown: "???"
        case .jun: L("Jun", "小君", "Jun").text
        case .gary: L("Gary, Halcyon Systems", "加里，Halcyon Systems", "Gary, Halcyon Systems").text
        case .weekly: L("Halcyon Weekly", "Halcyon 周刊", "Halcyon Semanal").text
        }
    }
}

/// Every letter in Halcyon Mail.
enum Letters {
    static func find(_ id: String) -> Letter? {
        // Echo's letters are built on demand, so only build them for an Echo letter.
        if let l = story.first(where: { $0.id == id }) { return l }
        if id.hasPrefix("s2-"), let l = Season2.letters.first(where: { $0.id == id }) { return l }
        if id.hasPrefix("update-"), let n = Int(id.dropFirst(7)), let e = Edition(rawValue: n) { return update(e) }
        if id.hasPrefix("holiday-") {
            let parts = id.split(separator: "-")
            if parts.count >= 2, let h = Holiday(rawValue: String(parts[1])) { return holiday(h) }
        }
        if id.hasPrefix("post-"), let day = Int(id.dropFirst(5)) { return postcard(day) }
        if id == "starter" { return starter }
        if id.hasPrefix("wrenbeat-") { return Season2.wrenBeat(String(id.dropFirst(9))) }
        if id.hasPrefix("weekly-"), let w = Int(id.dropFirst(7)) { return Weekly.letter(w) }
        return nil
    }

    /// Every scripted letter, one a day: Wren's story (30 days), then Echo's (Season2).
    static var script: [Letter] { story + Season2.letters }

    // MARK: - the story: one a day for the first 30 days

    static let story: [Letter] = [
        Letter(id: "hal-welcome", from: .halcyon,
               subject: L("Welcome to Halcyon Net!", "欢迎来到 Halcyon 网！", "¡Bienvenido a Halcyon Net!"),
               body: L("""
                       Hello, and welcome!

                       Your computer is now connected to Halcyon Net. Every day, the modem dials in and brings you one new letter. Some letters come with a gift.

                       Halcyon also counts your Uptime: how many days in a row you turn it on. Keep it going, and free system updates will arrive in the mail.

                       Here is a new wallpaper to start with. Tap Use as Wallpaper below.

                       Happy computing!
                       Halcyon Systems, Des Moines
                       """, """
                       你好，欢迎！

                       你的电脑已经连上 Halcyon 网。每天，调制解调器都会拨号上网，给你带来一封新信。有些信还附带礼物。

                       Halcyon 还会记录你的连续运行天数：你连续几天打开了它。坚持下去，免费的系统更新就会寄到你的邮箱。

                       先送你一张新壁纸。点下面的“设为壁纸”试试。

                       祝你用得开心！
                       Halcyon Systems，得梅因
                       """, """
                       ¡Hola y bienvenido!

                       Tu ordenador ya está conectado a Halcyon Net. Cada día, el módem marca y te trae una carta nueva. Algunas cartas traen un regalo.

                       Halcyon también cuenta tu racha: cuántos días seguidos lo enciendes. Si sigues así, te llegarán actualizaciones gratis por correo.

                       Para empezar, aquí tienes un fondo nuevo. Toca Usar como fondo, abajo.

                       ¡Feliz informática!
                       Halcyon Systems, Des Moines
                       """),
               gifts: [.picture("SUNSET.PIC", LetterArt.sunset)]),

        Letter(id: "wren-hello", from: .wren,
               subject: L("Hello? Is anybody there?", "喂？有人吗？", "¿Hola? ¿Hay alguien ahí?"),
               body: L("""
                       Hi. If you're reading this, you have my old computer.

                       My name is Wren. I'm 12. It's 1999, and everyone says that at midnight on New Year's Eve, the Y2K bug will make every computer forget what year it is. Maybe they'll all stop working.

                       So I wrote a program called TIMECAP. It sends one letter a day to whoever uses this computer after me. I'm putting my best things in here, just in case.

                       You can't write back. Sorry. TIMECAP only goes one way.

                       Wren
                       """, """
                       你好。如果你在读这封信，说明你拿到了我以前的电脑。

                       我叫小雀，今年 12 岁。现在是 1999 年，大家都说，到了今年最后一天的午夜，千年虫会让所有电脑忘记现在是哪一年。说不定它们全都会坏掉。

                       所以我写了一个程序，叫 TIMECAP。它每天给这台电脑的下一个主人寄一封信。我把我做过的最好的东西都放在这里，以防万一。

                       你没法回信。对不起。TIMECAP 只能单向寄信。

                       小雀
                       """, """
                       Hola. Si estás leyendo esto, tienes mi ordenador viejo.

                       Me llamo Wren y tengo 12 años. Estamos en 1999 y todo el mundo dice que a medianoche en Nochevieja, el bicho del año 2000 hará que todos los ordenadores olviden en qué año estamos. A lo mejor dejan de funcionar.

                       Así que escribí un programa llamado TIMECAP. Envía una carta al día a quien use este ordenador después de mí. Voy a guardar aquí mis mejores cosas, por si acaso.

                       No puedes contestar. Lo siento. TIMECAP solo funciona en una dirección.

                       Wren
                       """)),

        Letter(id: "hal-daily", from: .halcyon,
               subject: L("New: Daily Defrag", "新功能：每日磁盘整理", "Nuevo: Desfragmentar diario"),
               body: L("""
                       Good news! Defrag now has a Daily puzzle. Everyone in the world gets the same puzzle, and there is a new one every day.

                       Open Defrag and press Daily. When you finish, press Share to send your score to friends without giving away the answer.

                       We also attached a cheerful little song for your mornings.

                       Halcyon Systems
                       """, """
                       好消息！磁盘整理现在有每日谜题了。全世界的人玩的都是同一道题，每天换一道新的。

                       打开磁盘整理，按“每日”。完成以后，按“分享”就能把成绩发给朋友，而且不会泄露答案。

                       我们还附上了一首轻快的小曲，适合早上听。

                       Halcyon Systems
                       """, """
                       ¡Buenas noticias! Desfragmentar ahora tiene un rompecabezas diario. Todo el mundo recibe el mismo, y hay uno nuevo cada día.

                       Abre Desfragmentar y pulsa Diario. Cuando termines, pulsa Compartir para enviar tu resultado a tus amigos sin revelar la solución.

                       También te mandamos una canción alegre para tus mañanas.

                       Halcyon Systems
                       """),
               gifts: [.tune("MORNING.TUN", LetterArt.morning)]),

        Letter(id: "wren-floppy", from: .wren,
               subject: L("Meet Floppy", "这是软软", "Te presento a Disquete"),
               body: L("""
                       This is Floppy. He's my hamster. He sleeps all day and runs on his wheel all night, so he's awake when the computer is.

                       I drew him in Paint. It took three hours. One of his ears came out a bit big, but don't tell him.

                       He's called Floppy because when he sleeps, he goes flat, like a floppy disk.

                       Wren
                       """, """
                       这是软软，我的仓鼠。他白天一直睡觉，晚上整夜在轮子上跑，所以电脑开着的时候他也醒着。

                       我用画图画了他，画了三个小时。他有一只耳朵画得有点大，不过别告诉他。

                       他叫软软，是因为他睡觉的时候会变扁，扁得像一张软盘。

                       小雀
                       """, """
                       Este es Disquete, mi hámster. Duerme todo el día y corre en su rueda toda la noche, así que está despierto cuando el ordenador está encendido.

                       Lo dibujé en Pintar. Me llevó tres horas. Una oreja me quedó un poco grande, pero no se lo digas.

                       Se llama Disquete porque cuando duerme se queda plano, como un disquete.

                       Wren
                       """),
               gifts: [.picture("FLOPPY.PIC", LetterArt.floppy)]),

        Letter(id: "wren-jun", from: .wren,
               subject: L("Jun", "小君", "Jun"),
               body: L("""
                       My best friend is Jun. Jun lived next door until this summer, when Jun's family moved to another city.

                       Now we write to each other on Halcyon Net every day. Jun says the Y2K bug is nonsense and nothing will happen. Jun is usually right about things. Usually.

                       We used to race at Dial-Up. Jun's record is 11 digits with no mistakes. Mine is 9.

                       Wren
                       """, """
                       我最好的朋友叫小君。小君以前就住在我家隔壁，可是今年夏天，她们家搬到了另一个城市。

                       现在我们每天都在 Halcyon 网上给对方写信。小君说千年虫是胡说八道，什么事都不会发生。小君通常都是对的。通常。

                       我们以前常比赛玩拨号上网。小君的纪录是 11 个数字一个都没错。我的是 9 个。

                       小雀
                       """, """
                       Mi mejor amiga es Jun. Vivía en la casa de al lado hasta este verano, cuando su familia se mudó a otra ciudad.

                       Ahora nos escribimos todos los días por Halcyon Net. Jun dice que lo del año 2000 es una tontería y que no va a pasar nada. Jun casi siempre tiene razón. Casi siempre.

                       Antes echábamos carreras en Módem. El récord de Jun es de 11 números sin fallar. El mío es de 9.

                       Wren
                       """)),

        Letter(id: "hal-uptime", from: .halcyon,
               subject: L("About your Uptime", "关于连续运行天数", "Sobre tu racha"),
               body: L("""
                       Uptime is how many days in a row you have turned on your computer. You can see it each time Halcyon starts.

                       Missed a day? Don't worry. Your computer has a backup battery that saves your Uptime once a week.

                       At 7 days of Uptime, a free update arrives: Halcyon 97.

                       Here is a pair of headphones for your Pixel Pet, from all of us.

                       Halcyon Systems
                       """, """
                       连续运行天数，就是你连续几天打开了电脑。每次 Halcyon 启动时都能看到。

                       漏了一天？别担心。你的电脑有一块备用电池，每周能帮你保住一次连续天数。

                       连续运行满 7 天，就会收到免费更新：Halcyon 97。

                       送你的像素宠物一副耳机，这是我们大家的心意。

                       Halcyon Systems
                       """, """
                       Tu racha es cuántos días seguidos has encendido tu ordenador. La verás cada vez que Halcyon arranque.

                       ¿Te saltaste un día? No te preocupes. Tu ordenador tiene una batería de respaldo que salva tu racha una vez por semana.

                       Con 7 días seguidos te llegará una actualización gratis: Halcyon 97.

                       Aquí tienes unos auriculares para tu mascota píxel, de parte de todos nosotros.

                       Halcyon Systems
                       """),
               gifts: [.hat(PetArt.Hat.headphones)]),

        Letter(id: "wren-secret", from: .wren,
               subject: L("A secret", "一个秘密", "Un secreto"),
               body: L("""
                       I've decided something. I'm going to lock my most important letter with a code. The code is four numbers.

                       I'll hide each number in something I made: a picture, a song, a level and a riddle. You'll have to look carefully.

                       Don't worry. I'll tell you when each one comes.

                       Wren
                       """, """
                       我决定了一件事。我要用密码把我最重要的那封信锁起来。密码是四个数字。

                       我会把每个数字藏在我做的东西里：一幅画、一首歌、一个关卡和一个谜语。你得仔细看才行。

                       别担心，每个数字寄到的时候我都会告诉你。

                       小雀
                       """, """
                       He decidido algo. Voy a cerrar mi carta más importante con un código. El código tiene cuatro números.

                       Esconderé cada número en algo que hice: un dibujo, una canción, un nivel y una adivinanza. Tendrás que mirar con atención.

                       No te preocupes. Te avisaré cuando llegue cada uno.

                       Wren
                       """)),

        Letter(id: "wren-sky", from: .wren,
               subject: L("Number one", "第一个数字", "El número uno"),
               body: L("""
                       Last night I couldn't sleep, so I painted the sky outside my window.

                       Look at the brightest stars, the yellow ones. They draw the first number. Open the picture in Paint to see it better.

                       Floppy helped. (Floppy did not help.)

                       Wren
                       """, """
                       昨晚我睡不着，就把窗外的夜空画了下来。

                       看那些最亮的星星，黄色的那些。它们连起来就是第一个数字。用画图打开会看得更清楚。

                       软软帮了忙。（软软并没有帮忙。）

                       小雀
                       """, """
                       Anoche no podía dormir, así que pinté el cielo que se ve desde mi ventana.

                       Mira las estrellas más brillantes, las amarillas. Forman el primer número. Abre el dibujo en Pintar para verlo mejor.

                       Disquete me ayudó. (Disquete no me ayudó.)

                       Wren
                       """),
               gifts: [.picture("SKY.PIC", LetterArt.sky)]),

        Letter(id: "hal-waves", from: .halcyon,
               subject: L("A gift for your desktop", "送你的桌面一份礼物", "Un regalo para tu escritorio"),
               body: L("""
                       Thank you for using Halcyon. Here is a brand new wallpaper, painted by our art department (Gary).

                       It repeats across the whole screen without a seam. Gary is very proud of that.

                       Halcyon Systems
                       """, """
                       感谢你使用 Halcyon。这是一张全新的壁纸，由我们的美术部（就是加里）绘制。

                       它可以铺满整个屏幕，一点接缝都看不出来。加里对此非常骄傲。

                       Halcyon Systems
                       """, """
                       Gracias por usar Halcyon. Aquí tienes un fondo nuevo, pintado por nuestro departamento de arte (Gary).

                       Se repite por toda la pantalla sin que se note la unión. Gary está muy orgulloso.

                       Halcyon Systems
                       """),
               gifts: [.picture("WAVES.PIC", LetterArt.waves)]),

        Letter(id: "wren-drill", from: .wren,
               subject: L("Beans", "豆子", "Alubias"),
               body: L("""
                       Today my dad filled the bathtub with water "just in case" and bought 40 cans of beans. Mom says that's too many beans. Dad says there's no such thing.

                       At school we practised what to do if the lights go out at midnight. The answer is: go to sleep. I could have told them that.

                       Wren
                       """, """
                       今天我爸爸把浴缸灌满了水，说是“以防万一”，还买了 40 罐豆子。妈妈说豆子太多了。爸爸说豆子永远不嫌多。

                       在学校，我们练习了午夜停电时该怎么办。答案是：去睡觉。这个我早就知道。

                       小雀
                       """, """
                       Hoy mi padre llenó la bañera de agua "por si acaso" y compró 40 latas de alubias. Mamá dice que son demasiadas alubias. Papá dice que eso no existe.

                       En el colegio practicamos qué hacer si se va la luz a medianoche. La respuesta es: irse a dormir. Eso ya lo sabía.

                       Wren
                       """)),

        Letter(id: "wren-song", from: .wren,
               subject: L("Number two", "第二个数字", "El número dos"),
               body: L("""
                       I made a song in Tune Box. It's called Rain on the Roof.

                       Count how many times the big drum plays. That's the second number. The big drum is BD, the first drum row.

                       Play it loud. (Not too loud. Floppy is sleeping.)

                       Wren
                       """, """
                       我用音乐盒做了一首歌，叫《屋顶上的雨》。

                       数一数大鼓响了几下，那就是第二个数字。大鼓就是 BD，鼓的第一行。

                       大声放吧。（也别太大声，软软在睡觉。）

                       小雀
                       """, """
                       Hice una canción en Caja de música. Se llama Lluvia en el tejado.

                       Cuenta cuántas veces suena el bombo. Ese es el segundo número. El bombo es BD, la primera fila de tambores.

                       Ponla fuerte. (No demasiado. Disquete está durmiendo.)

                       Wren
                       """),
               gifts: [.tune("RAIN.TUN", LetterArt.rain)]),

        Letter(id: "hal-vault", from: .halcyon,
               subject: L("Free level: The Vault", "免费关卡：金库", "Nivel gratis: La cámara"),
               body: L("""
                       Our designers built a new Quest Maker level just for you. Collect every coin, find the key, and reach the flag.

                       Watch out for the slime. It never takes a day off.

                       Halcyon Systems
                       """, """
                       我们的设计师专门为你做了一个新关卡。收集所有金币，找到钥匙，然后到达旗子。

                       小心史莱姆。它从来不休息。

                       Halcyon Systems
                       """, """
                       Nuestros diseñadores crearon un nivel nuevo de Creador de aventuras solo para ti. Recoge todas las monedas, encuentra la llave y llega a la bandera.

                       Cuidado con el slime. Nunca se toma un día libre.

                       Halcyon Systems
                       """),
               gifts: [.level("VAULT.LVL", { LetterArt.vaultLevel })]),

        Letter(id: "wren-quiet", from: .wren,
               subject: L("Quiet", "安静", "Silencio"),
               body: L("""
                       Jun hasn't written back for six days. That has never happened before.

                       Maybe Jun's modem is broken. Maybe Jun is busy at the new school and has new friends now.

                       I wrote three letters anyway.

                       Wren
                       """, """
                       小君已经六天没回信了。以前从来没有这样过。

                       也许是她的调制解调器坏了。也许她在新学校太忙，已经有了新朋友。

                       我还是写了三封信。

                       小雀
                       """, """
                       Jun lleva seis días sin contestar. Eso nunca había pasado.

                       A lo mejor se le rompió el módem. A lo mejor está ocupada en el colegio nuevo y ya tiene amigos nuevos.

                       Le escribí tres cartas de todas formas.

                       Wren
                       """)),

        Letter(id: "wren-locked", from: .wren,
               subject: L("LOCKED: my secret", "已上锁：我的秘密", "CERRADA: mi secreto"),
               body: L("""
                       This is my most important letter. It's locked.

                       Type the four numbers to open it: the picture, then the song, then the level, then the riddle.

                       The level and the riddle haven't come yet. Be patient!

                       Wren
                       """, """
                       这是我最重要的一封信。它上锁了。

                       输入四个数字就能打开：先是画，然后是歌，然后是关卡，最后是谜语。

                       关卡和谜语还没寄到。耐心一点！

                       小雀
                       """, """
                       Esta es mi carta más importante. Está cerrada.

                       Escribe los cuatro números para abrirla: el del dibujo, luego el de la canción, luego el del nivel y por último el de la adivinanza.

                       El nivel y la adivinanza todavía no han llegado. ¡Paciencia!

                       Wren
                       """),
               gifts: [.hat(PetArt.Hat.kingfisher)],
               code: "4725",
               secret: L("""
                         You did it! Here is my secret.

                         My mom works at Halcyon Systems. When I was eight, they needed a little picture for the start button, so I drew a kingfisher. And they used it!

                         So every time this computer starts, the first thing you see is my drawing. I never told anyone except Jun.

                         I made a tiny kingfisher hat for your pet. It's attached.

                         Wren
                         """, """
                         你做到了！这就是我的秘密。

                         我妈妈在 Halcyon Systems 上班。我八岁那年，他们需要一个小图案放在开始按钮上，我就画了一只翠鸟。结果他们真的用了！

                         所以每次这台电脑启动，你看到的第一样东西就是我的画。这件事我只告诉过小君。

                         我给你的宠物做了一顶小小的翠鸟帽子，在附件里。

                         小雀
                         """, """
                         ¡Lo lograste! Este es mi secreto.

                         Mi madre trabaja en Halcyon Systems. Cuando yo tenía ocho años, necesitaban un dibujito para el botón de inicio, así que dibujé un martín pescador. ¡Y lo usaron!

                         Así que cada vez que este ordenador arranca, lo primero que ves es mi dibujo. Nunca se lo conté a nadie, solo a Jun.

                         Hice un sombrerito de martín pescador para tu mascota. Va adjunto.

                         Wren
                         """)),

        Letter(id: "hal-snack", from: .halcyon,
               subject: L("A treat for your pet", "给宠物的小点心", "Un premio para tu mascota"),
               body: L("""
                       Pets work hard too. Walking on the taskbar all day is tiring!

                       Attached is one Halcyon Snack. Tap Give Snack and watch your pet's food bar fill up.

                       Halcyon Systems
                       """, """
                       宠物也很辛苦。整天在任务栏上走来走去可累了！

                       附件里有一份 Halcyon 小点心。点“喂点心”，看看宠物的饱食度涨起来。

                       Halcyon Systems
                       """, """
                       Las mascotas también trabajan mucho. ¡Caminar por la barra de tareas todo el día cansa!

                       Te adjuntamos un bocadillo Halcyon. Toca Dar bocadillo y mira cómo se llena la barra de comida de tu mascota.

                       Halcyon Systems
                       """),
               gifts: [.snack]),

        Letter(id: "wren-level", from: .wren,
               subject: L("Number three", "第三个数字", "El número tres"),
               body: L("""
                       I built a level in Quest Maker. It's called WREN.LVL.

                       Open it in Quest Maker and look at the coins before you play. The coins make the third number.

                       Then play it. Watch out for the slime at the bottom. Its name is Gerald.

                       Wren
                       """, """
                       我在关卡制作器里做了一个关卡，叫 WREN.LVL。

                       先别玩，用关卡制作器打开它，看看金币。金币摆成的就是第三个数字。

                       然后再玩。小心底下那只史莱姆，它叫杰拉德。

                       小雀
                       """, """
                       Hice un nivel en Creador de aventuras. Se llama WREN.LVL.

                       Ábrelo en Creador de aventuras y mira las monedas antes de jugar. Las monedas forman el tercer número.

                       Luego juégalo. Cuidado con el slime de abajo. Se llama Gerardo.

                       Wren
                       """),
               gifts: [.level("WREN.LVL", { LetterArt.wrenLevel })]),

        Letter(id: "wren-junback", from: .wren,
               subject: L("JUN WROTE BACK", "小君回信了", "JUN CONTESTÓ"),
               body: L("""
                       JUN WROTE BACK!!!

                       Jun's computer caught a virus called Mr. Wiggles, and it took a whole week to fix. Jun's dad had to carry it to a shop.

                       Jun says hi to Floppy. Jun also says, and I quote: "Y2K is nonsense."

                       I'm so happy I ate a whole cookie in one bite.

                       Wren
                       """, """
                       小君回信了！！！

                       小君的电脑中了一个叫“扭扭先生”的病毒，修了整整一个星期。她爸爸只好把电脑抱到店里去修。

                       小君向软软问好。小君还说，原话是：“千年虫是胡说八道。”

                       我开心得一口吃掉了一整块饼干。

                       小雀
                       """, """
                       ¡¡¡JUN CONTESTÓ!!!

                       Al ordenador de Jun le entró un virus llamado Señor Meneos y tardaron una semana entera en arreglarlo. Su padre tuvo que llevarlo a una tienda.

                       Jun saluda a Disquete. Jun también dice, y cito: "Lo del año 2000 es una tontería".

                       Estoy tan feliz que me comí una galleta entera de un bocado.

                       Wren
                       """)),

        Letter(id: "hal-tiles", from: .halcyon,
               subject: L("Tiles for your desktop", "桌面瓷砖", "Azulejos para tu escritorio"),
               body: L("""
                       Gary has been busy again. This wallpaper looks like the floor of our lobby in Des Moines, which Gary also designed.

                       Please do not ask Gary about the lobby. It is a long story.

                       Halcyon Systems
                       """, """
                       加里又忙起来了。这张壁纸看起来像我们得梅因大厅的地板，那也是加里设计的。

                       请不要问加里关于大厅的事。说来话长。

                       Halcyon Systems
                       """, """
                       Gary ha vuelto a estar ocupado. Este fondo se parece al suelo de nuestro vestíbulo en Des Moines, que también diseñó Gary.

                       Por favor, no le preguntes a Gary por el vestíbulo. Es una larga historia.

                       Halcyon Systems
                       """),
               gifts: [.picture("TILES.PIC", LetterArt.tiles)]),

        Letter(id: "wren-riddle", from: .wren,
               subject: L("Number four", "第四个数字", "El número cuatro"),
               body: L("""
                       Here is the riddle for the last number.

                       Count Floppy's legs. Then add how many best friends I have.

                       (If you don't know, read my old letters. Floppy has the normal number of legs for a hamster.)

                       Now you have all four: picture, song, level, riddle. Go and open my letter!

                       Wren
                       """, """
                       这是最后一个数字的谜语。

                       数一数软软有几条腿。再加上我有几个最好的朋友。

                       （不知道的话，就翻翻我以前的信。软软的腿和普通仓鼠一样多。）

                       现在四个数字你都有了：画、歌、关卡、谜语。快去打开我的信吧！

                       小雀
                       """, """
                       Aquí está la adivinanza del último número.

                       Cuenta las patas de Disquete. Luego suma cuántas mejores amigas tengo.

                       (Si no lo sabes, lee mis cartas antiguas. Disquete tiene las patas normales de un hámster.)

                       Ya tienes los cuatro: dibujo, canción, nivel y adivinanza. ¡Ve a abrir mi carta!

                       Wren
                       """)),

        Letter(id: "wren-prompt", from: .wren,
               subject: L("Mom's secret", "妈妈的秘密", "El secreto de mamá"),
               body: L("""
                       Mom told me a secret about Halcyon. I'm not supposed to tell anyone, but you're different.

                       Open About Halcyon and tap my kingfisher five times. Something happens. That's all I'm allowed to say.

                       Wren
                       """, """
                       妈妈告诉了我一个关于 Halcyon 的秘密。我本来不该告诉别人，不过你不一样。

                       打开“关于 Halcyon”，在我的翠鸟上点五下。会发生一件事。我只能说这么多。

                       小雀
                       """, """
                       Mamá me contó un secreto sobre Halcyon. No debería contárselo a nadie, pero contigo es distinto.

                       Abre Acerca de Halcyon y toca mi martín pescador cinco veces. Pasa algo. Es todo lo que puedo decir.

                       Wren
                       """)),

        Letter(id: "hal-disco", from: .halcyon,
               subject: L("Time to dance", "跳舞时间到", "Hora de bailar"),
               body: L("""
                       Our engineers made this song at the office party. Nobody knows who pressed Save.

                       Open it in Tune Box. Try changing the instrument to Bell. Trust us.

                       Halcyon Systems
                       """, """
                       这首歌是我们的工程师在公司派对上做的。没人知道是谁按了保存。

                       用音乐盒打开它。试试把乐器换成钟声。相信我们。

                       Halcyon Systems
                       """, """
                       Nuestros ingenieros hicieron esta canción en la fiesta de la oficina. Nadie sabe quién pulsó Guardar.

                       Ábrela en Caja de música. Prueba a cambiar el instrumento a Campana. Confía en nosotros.

                       Halcyon Systems
                       """),
               gifts: [.tune("DISCO.TUN", LetterArt.disco)]),

        Letter(id: "wren-escape", from: .wren,
               subject: L("Floppy escaped!", "软软跑了！", "¡Disquete se escapó!"),
               body: L("""
                       Floppy escaped last night! We looked everywhere: under the bed, behind the fridge, inside Dad's bean cans.

                       This morning I found him asleep in the box where I keep my floppy disks. Flat, of course.

                       I think he was trying to be a real one.

                       Wren
                       """, """
                       软软昨晚跑掉了！我们到处找：床底下、冰箱后面、爸爸的豆子罐头里。

                       今天早上，我发现他睡在我放软盘的盒子里。当然，睡得扁扁的。

                       我觉得他是想变成一张真正的软盘。

                       小雀
                       """, """
                       ¡Anoche Disquete se escapó! Buscamos por todas partes: debajo de la cama, detrás de la nevera, dentro de las latas de alubias de papá.

                       Esta mañana lo encontré dormido en la caja donde guardo mis disquetes. Plano, claro.

                       Creo que quería ser uno de verdad.

                       Wren
                       """)),

        Letter(id: "wren-plan", from: .wren,
               subject: L("The plan", "计划", "El plan"),
               body: L("""
                       Jun and I have a plan for New Year's Eve. At 11:59 we'll both be online. At exactly 12:00, we'll each send a message.

                       If the messages arrive, the world didn't end.

                       If they don't arrive, I'll go and knock on Jun's door. It's only 300 miles.

                       Wren
                       """, """
                       小君和我想好了跨年夜的计划。11 点 59 分我们都上线，12 点整，我们各自发一条消息。

                       如果消息寄到了，就说明世界没有毁灭。

                       如果没寄到，我就去敲小君家的门。也就 500 公里而已。

                       小雀
                       """, """
                       Jun y yo tenemos un plan para Nochevieja. A las 11:59 estaremos en línea. A las 12:00 en punto, cada quien enviará un mensaje.

                       Si los mensajes llegan, el mundo no se acabó.

                       Si no llegan, iré a llamar a su puerta. Solo son 500 kilómetros.

                       Wren
                       """)),

        Letter(id: "hal-floppyhat", from: .halcyon,
               subject: L("A hat from the archive", "档案室里找到的帽子", "Un sombrero del archivo"),
               body: L("""
                       While cleaning the archive, we found a box of old floppy disks. One of them fits perfectly on a pet's head.

                       It is attached. Please do not try to read your pet.

                       Halcyon Systems
                       """, """
                       打扫档案室的时候，我们找到一盒旧软盘。其中一张刚好能戴在宠物头上。

                       它在附件里。请不要试图读取你的宠物。

                       Halcyon Systems
                       """, """
                       Limpiando el archivo encontramos una caja de disquetes viejos. Uno le queda perfecto en la cabeza a una mascota.

                       Va adjunto. Por favor, no intentes leer a tu mascota.

                       Halcyon Systems
                       """),
               gifts: [.hat(PetArt.Hat.floppy)]),

        Letter(id: "wren-scared", from: .wren,
               subject: L("What if", "如果", "¿Y si...?"),
               body: L("""
                       What if Jun is wrong this time?

                       If all the computers stop, I won't be able to write to Jun anymore. And you won't get the rest of my letters.

                       So I wrote Jun's address on real paper and put it in my sock drawer. Paper doesn't have a Y2K bug.

                       Wren
                       """, """
                       要是这次小君错了怎么办？

                       如果所有电脑都停了，我就再也没法给小君写信了。你也收不到我剩下的信了。

                       所以我把小君的地址写在真正的纸上，放进了我的袜子抽屉。纸可没有千年虫。

                       小雀
                       """, """
                       ¿Y si esta vez Jun se equivoca?

                       Si todos los ordenadores se apagan, ya no podré escribirle a Jun. Y tú no recibirás el resto de mis cartas.

                       Así que escribí la dirección de Jun en papel de verdad y la guardé en el cajón de los calcetines. El papel no tiene el bicho del año 2000.

                       Wren
                       """)),

        Letter(id: "wren-check", from: .wren,
               subject: L("Did you open it?", "你打开了吗？", "¿La abriste?"),
               body: L("""
                       Did you open my locked letter yet?

                       Remember the order: the stars in the picture, the big drum in the song, the coins in the level, and the riddle.

                       If you're stuck, ask Floppy. He won't know either, but he's good company.

                       Wren
                       """, """
                       你打开我那封上锁的信了吗？

                       记住顺序：画里的星星，歌里的大鼓，关卡里的金币，还有谜语。

                       要是卡住了，就问问软软。他也不知道，不过他是个好伙伴。

                       小雀
                       """, """
                       ¿Ya abriste mi carta cerrada?

                       Recuerda el orden: las estrellas del dibujo, el bombo de la canción, las monedas del nivel y la adivinanza.

                       Si te atascas, pregúntale a Disquete. Él tampoco lo sabrá, pero es buena compañía.

                       Wren
                       """)),

        Letter(id: "hal-stars", from: .halcyon,
               subject: L("Out of this world", "来自外太空", "De otro mundo"),
               body: L("""
                       To celebrate the end of the century, Gary painted space. He says it's a planet he discovered. We are not sure that's how planets work.

                       Enjoy your new wallpaper!

                       Halcyon Systems
                       """, """
                       为了庆祝本世纪结束，加里画了一幅太空。他说那是他发现的一颗行星。我们不太确定行星是不是这样发现的。

                       请享用你的新壁纸！

                       Halcyon Systems
                       """, """
                       Para celebrar el fin de siglo, Gary pintó el espacio. Dice que es un planeta que descubrió él. No estamos seguros de que los planetas funcionen así.

                       ¡Disfruta de tu nuevo fondo!

                       Halcyon Systems
                       """),
               gifts: [.picture("STARS.PIC", LetterArt.stars)]),

        Letter(id: "wren-dec31", from: .wren,
               subject: L("December 31, 1999", "1999 年 12 月 31 日", "31 de diciembre de 1999"),
               body: L("""
                       It's the last day of 1999.

                       Mom made noodles. Dad checked the beans twice. Floppy is asleep in the floppy box again.

                       Jun and I are online. Three hours to go. Whatever happens, thank you for reading my letters.

                       Wren
                       """, """
                       今天是 1999 年的最后一天。

                       妈妈做了面条。爸爸把豆子检查了两遍。软软又睡在软盘盒子里了。

                       小君和我都在线上。还有三个小时。不管发生什么，谢谢你读我的信。

                       小雀
                       """, """
                       Es el último día de 1999.

                       Mamá hizo fideos. Papá revisó las alubias dos veces. Disquete vuelve a dormir en la caja de los disquetes.

                       Jun y yo estamos en línea. Faltan tres horas. Pase lo que pase, gracias por leer mis cartas.

                       Wren
                       """)),

        Letter(id: "wren-2000", from: .wren,
               subject: L("IT'S 2000!!!", "2000 年了！！！", "¡¡¡ES 2000!!!"),
               body: L("""
                       IT'S THE YEAR 2000!!!

                       Nothing happened. The lights are on. The computer is fine. Floppy didn't even wake up.

                       Jun's message arrived at 12:00 and 4 seconds. It said: "Told you."

                       Jun was right. Again.

                       Wren
                       """, """
                       现在是 2000 年了！！！

                       什么事都没发生。灯还亮着，电脑好好的，软软连醒都没醒。

                       小君的消息在 12 点 0 分 4 秒到了。上面写着：“早说了吧。”

                       小君又说对了。

                       小雀
                       """, """
                       ¡¡¡ES EL AÑO 2000!!!

                       No pasó nada. Las luces siguen encendidas. El ordenador está bien. Disquete ni se despertó.

                       El mensaje de Jun llegó a las 12:00 y 4 segundos. Decía: "Te lo dije".

                       Jun tenía razón. Otra vez.

                       Wren
                       """)),

        Letter(id: "wren-now", from: .wren,
               subject: L("Hello from the future", "来自未来的问候", "Hola desde el futuro"),
               body: L("""
                       Hello! This is Wren. The grown-up one.

                       TIMECAP just sent me a message I never expected: "All letters delivered." So someone read them all. You did.

                       Jun and I still write to each other every week, on our phones now. Floppy lived to be very old, for a hamster. And the kingfisher is still on the start button.

                       Thank you for looking after my old computer. Here is the kingfisher, painted properly this time.

                       Wren
                       """, """
                       你好！我是小雀，长大以后的小雀。

                       TIMECAP 刚刚给我发了一条我从没想过会收到的消息：“所有信件已送达。”也就是说，有人把它们全读完了。就是你。

                       小君和我现在还每周写信，只不过是用手机了。软软活了很久很久，在仓鼠里算是长寿的。那只翠鸟也还在开始按钮上。

                       谢谢你照顾我的旧电脑。这是那只翠鸟，这次我好好地画了一遍。

                       小雀
                       """, """
                       ¡Hola! Soy Wren. La versión adulta.

                       TIMECAP acaba de enviarme un mensaje que nunca esperé: "Todas las cartas entregadas". O sea, alguien las leyó todas. Fuiste tú.

                       Jun y yo todavía nos escribimos cada semana, ahora por el móvil. Disquete vivió muchísimo, para ser un hámster. Y el martín pescador sigue en el botón de inicio.

                       Gracias por cuidar mi ordenador viejo. Aquí tienes el martín pescador, esta vez bien pintado.

                       Wren
                       """),
               gifts: [.picture("WRENBIRD.PIC", LetterArt.wrenBird)]),
    ]

    // MARK: - system updates (Uptime 7, 14, 30)

    static func update(_ e: Edition) -> Letter {
        let bodies: [L] = [
            L("", "", ""),
            L("""
              Congratulations! Your computer has been on for 7 days in a row.

              As a thank-you, here is Halcyon 97, free. It has new colours and a new startup screen. Everything else stays where you left it.

              Tap Install below. Halcyon will restart to finish. You can switch back any time in Control Panel.

              Halcyon Systems
              """, """
              恭喜！你的电脑已经连续运行 7 天了。

              为了感谢你，免费送你 Halcyon 97。它有新的颜色和新的开机画面，其他东西都原样保留。

              点下面的“安装”，Halcyon 会重新启动来完成安装。你随时可以在控制面板里换回来。

              Halcyon Systems
              """, """
              ¡Felicidades! Tu ordenador lleva 7 días seguidos encendido.

              Para darte las gracias, aquí tienes Halcyon 97, gratis. Tiene colores nuevos y una pantalla de inicio nueva. Todo lo demás se queda donde lo dejaste.

              Toca Instalar abajo. Halcyon se reiniciará para terminar. Puedes volver atrás cuando quieras en el Panel de control.

              Halcyon Systems
              """),
            L("""
              Two whole weeks in a row! Your computer must really like you.

              Halcyon 98 is ready to install. It's calm, but faster. (It isn't really faster. It just feels that way.)

              Tap Install below. You can switch back any time in Control Panel.

              Halcyon Systems
              """, """
              整整连续两周！你的电脑一定很喜欢你。

              Halcyon 98 已经可以安装了。一样安静，但更快。（其实并没有更快，只是感觉更快。）

              点下面的“安装”。你随时可以在控制面板里换回来。

              Halcyon Systems
              """, """
              ¡Dos semanas seguidas! Tu ordenador debe de quererte mucho.

              Halcyon 98 está listo para instalar. Tranquilo, pero más rápido. (En realidad no es más rápido. Solo lo parece.)

              Toca Instalar abajo. Puedes volver atrás cuando quieras en el Panel de control.

              Halcyon Systems
              """),
            L("""
              30 days in a row. That's a whole month of Uptime!

              You have earned the most advanced system we have ever made: Halcyon 2000. It is ready for the new millennium, and so are you.

              Tap Install below. You can switch back any time in Control Panel.

              Halcyon Systems
              """, """
              连续 30 天，整整一个月的连续运行！

              你赢得了我们做过的最先进的系统：Halcyon 2000。它已经为新千年做好了准备，你也是。

              点下面的“安装”。你随时可以在控制面板里换回来。

              Halcyon Systems
              """, """
              30 días seguidos. ¡Un mes entero de racha!

              Te has ganado el sistema más avanzado que hemos hecho: Halcyon 2000. Está listo para el nuevo milenio, y tú también.

              Toca Instalar abajo. Puedes volver atrás cuando quieras en el Panel de control.

              Halcyon Systems
              """),
        ]
        let n = e.fullName
        return Letter(id: "update-\(e.rawValue)", from: .halcyon,
                      subject: L("Free update: \(n)", "免费更新：\(n)", "Actualización gratis: \(n)"),
                      body: bodies[e.rawValue], gifts: [.edition(e)])
    }

    // MARK: - holidays

    static func holiday(_ h: Holiday) -> Letter {
        switch h {
        case .halloween:
            return Letter(id: "holiday", from: .halcyon,
                          subject: L("Happy Halloween!", "万圣节快乐！", "¡Feliz Halloween!"),
                          body: L("""
                                  Something spooky is happening on your desktop. Don't worry, the bats are friendly. They only eat bugs. (Y2K bugs.)

                                  Here is a pumpkin hat for your pet, and a picture for your wallpaper.

                                  Halcyon Systems
                                  """, """
                                  你的桌面上发生了一些吓人的事。别担心，蝙蝠很友善，它们只吃虫子。（千年虫。）

                                  送你的宠物一顶南瓜帽，再送你一张壁纸。

                                  Halcyon Systems
                                  """, """
                                  Algo espeluznante está pasando en tu escritorio. No te preocupes, los murciélagos son amables. Solo comen bichos. (Bichos Y2K.)

                                  Aquí tienes un sombrero de calabaza para tu mascota y un dibujo para tu fondo.

                                  Halcyon Systems
                                  """),
                          gifts: [.hat(PetArt.Hat.pumpkin), .picture("SPOOKY.PIC", LetterArt.spooky)])
        case .winter:
            return Letter(id: "holiday", from: .halcyon,
                          subject: L("It's snowing!", "下雪啦！", "¡Está nevando!"),
                          body: L("""
                                  It's snowing on your desktop! It will keep snowing all of December.

                                  We knitted a warm hat for your pet, so it can keep walking on the taskbar. Gary drew a snowman, too.

                                  Halcyon Systems
                                  """, """
                                  你的桌面下雪啦！整个十二月都会一直下。

                                  我们给你的宠物织了一顶暖和的帽子，这样它就能继续在任务栏上散步了。加里还画了一个雪人。

                                  Halcyon Systems
                                  """, """
                                  ¡Está nevando en tu escritorio! Seguirá nevando todo diciembre.

                                  Le tejimos un gorro calentito a tu mascota para que pueda seguir paseando por la barra de tareas. Gary también dibujó un muñeco de nieve.

                                  Halcyon Systems
                                  """),
                          gifts: [.hat(PetArt.Hat.beanie), .picture("SNOWMAN.PIC", LetterArt.snowman)])
        case .newYear:
            return Letter(id: "holiday", from: .halcyon,
                          subject: L("Happy New Year!", "新年快乐！", "¡Feliz Año Nuevo!"),
                          body: L("""
                                  Happy New Year from all of us at Halcyon Systems! Look up: there are fireworks on your desktop.

                                  We wrote a song to start the year. Set it as your startup sound for a party every morning.

                                  Halcyon Systems
                                  """, """
                                  Halcyon Systems 全体员工祝你新年快乐！抬头看看，你的桌面上在放烟花。

                                  我们写了一首新年歌。把它设为开机音乐，每天早上都像开派对。

                                  Halcyon Systems
                                  """, """
                                  ¡Feliz Año Nuevo de parte de todos en Halcyon Systems! Mira arriba: hay fuegos artificiales en tu escritorio.

                                  Escribimos una canción para empezar el año. Úsala como sonido de inicio y tendrás una fiesta cada mañana.

                                  Halcyon Systems
                                  """),
                          gifts: [.tune("NEWYEAR.TUN", LetterArt.newYear), .picture("FIREWORK.PIC", LetterArt.fireworks)])
        case .lunarNewYear:
            return Letter(id: "holiday", from: .halcyon,
                          subject: L("Happy Lunar New Year!", "春节快乐！", "¡Feliz Año Nuevo Lunar!"),
                          body: L("""
                                  Happy Lunar New Year! Red lanterns are hanging on your desktop until the Lantern Festival.

                                  Here is a red envelope for your pet. Inside: one very lucky snack. And a lantern picture for you.

                                  Halcyon Systems
                                  """, """
                                  春节快乐！红灯笼会一直挂在你的桌面上，直到元宵节。

                                  给你的宠物发个红包，里面是一份特别幸运的点心。还有一张灯笼画送给你。

                                  Halcyon Systems
                                  """, """
                                  ¡Feliz Año Nuevo Lunar! Hay farolillos rojos en tu escritorio hasta la Fiesta de los Faroles.

                                  Aquí tienes un sobre rojo para tu mascota. Dentro: un bocadillo de la suerte. Y un dibujo de farolillos para ti.

                                  Halcyon Systems
                                  """),
                          gifts: [.snack, .picture("LANTERN.PIC", LetterArt.lanterns)])
        case .birthday:
            return Letter(id: "holiday", from: .halcyon,
                          subject: L("Happy birthday!", "生日快乐！", "¡Feliz cumpleaños!"),
                          body: L("""
                                  Happy birthday from Halcyon Systems! Your pet is wearing its party hat today, just for you.

                                  We made you a cake and a song. The cake has no calories. The song has a lot of drums.

                                  Halcyon Systems
                                  """, """
                                  Halcyon Systems 祝你生日快乐！你的宠物今天专门为你戴上了派对帽。

                                  我们给你做了一个蛋糕和一首歌。蛋糕没有热量。歌里有很多鼓。

                                  Halcyon Systems
                                  """, """
                                  ¡Feliz cumpleaños de parte de Halcyon Systems! Hoy tu mascota lleva su gorro de fiesta, solo por ti.

                                  Te hicimos un pastel y una canción. El pastel no tiene calorías. La canción tiene muchos tambores.

                                  Halcyon Systems
                                  """),
                          gifts: [.picture("CAKE.PIC", LetterArt.cake), .tune("BIRTHDAY.TUN", LetterArt.birthday)])
        }
    }

    // MARK: - Getting Started diploma

    static let starter = Letter(id: "starter", from: .halcyon,
        subject: L("You finished Getting Started!", "你完成了新手任务！", "¡Terminaste Primeros pasos!"),
        body: L("""
                Well done! You hatched a pet, painted a picture, decorated your desktop, beat Defrag and read your mail. You are now an official Halcyon expert.

                Here is your graduation cap. Your pet can wear it to show everyone.

                Halcyon Systems
                """, """
                干得好！你孵出了宠物，画了一幅画，布置了桌面，通关了磁盘整理，还读了信。你现在是正式的 Halcyon 专家了。

                这是你的学士帽。让你的宠物戴上，给大家看看。

                Halcyon Systems
                """, """
                ¡Muy bien! Incubaste una mascota, pintaste un dibujo, decoraste tu escritorio, ganaste en Desfragmentar y leíste tu correo. Ahora eres oficialmente una persona experta en Halcyon.

                Aquí tienes tu birrete de graduación. Tu mascota puede ponérselo para que todos lo vean.

                Halcyon Systems
                """),
        gifts: [.hat(PetArt.Hat.gradCap)])

    // MARK: - a postcard every day after the story ends

    static func postcard(_ day: Int) -> Letter {
        let f = fortunes[((day % fortunes.count) + fortunes.count) % fortunes.count]
        let defrag = DefragGame.number(onDay: day)
        var gifts: [Gift] = []
        var extra = L("", "", "")
        if day % 3 == 0 {
            gifts.append(.snack)
            extra = L("\n\nA snack for your pet is attached.", "\n\n附件里有一份给宠物的点心。", "\n\nTe adjuntamos un bocadillo para tu mascota.")
        } else if day % 5 == 1 {
            gifts.append(.picture("PAT\(day % 1000).PIC", { LetterArt.pattern(day) }))
            extra = L("\n\nGary made today's wallpaper. No two are the same.", "\n\n今天的壁纸是加里做的。每一张都不一样。",
                      "\n\nGary hizo el fondo de hoy. No hay dos iguales.")
        }
        return Letter(id: "post-\(day)", from: .daily,
                      subject: L("Your fortune for today", "今日运势", "Tu fortuna de hoy"),
                      body: L(f.en + "\n\nToday's Daily Defrag is #\(defrag). Good luck!" + extra.en,
                              f.zh + "\n\n今天的每日磁盘整理是第 \(defrag) 题。祝你好运！" + extra.zh,
                              f.es + "\n\nEl Desfragmentar diario de hoy es el n.º \(defrag). ¡Suerte!" + extra.es),
                      gifts: gifts)
    }

    static let fortunes: [L] = [
        L("A tidy desktop is a happy desktop.", "桌面整洁，心情愉快。", "Un escritorio ordenado es un escritorio feliz."),
        L("Today is a good day to save your work.", "今天是保存文件的好日子。", "Hoy es un buen día para guardar tu trabajo."),
        L("Someone is thinking about you. It might be your pet.", "有人在想你。可能是你的宠物。", "Alguien está pensando en ti. Puede que sea tu mascota."),
        L("The bug you are looking for is behind you.", "你要找的虫子就在你身后。", "El bicho que buscas está detrás de ti."),
        L("Big things come on small floppy disks.", "大事情也能装进小软盘。", "Las grandes cosas caben en disquetes pequeños."),
        L("You will make something today that makes someone smile.", "今天你会做出让别人微笑的东西。", "Hoy harás algo que hará sonreír a alguien."),
        L("Patience is a modem at 56k.", "耐心就是 56k 的调制解调器。", "La paciencia es un módem a 56k."),
        L("Lucky colour: teal. Lucky number: 96.", "幸运色：青绿色。幸运数字：96。", "Color de la suerte: turquesa. Número de la suerte: 96."),
        L("Every maze has a way out. Usually.", "每个迷宫都有出口。通常是这样。", "Todo laberinto tiene salida. Casi siempre."),
        L("Take a break. Even computers have screen savers.", "休息一下吧。电脑也有屏幕保护程序。", "Descansa un poco. Hasta los ordenadores tienen salvapantallas."),
        L("Your next song will be your best one yet.", "你的下一首歌会是你最好的作品。", "Tu próxima canción será la mejor hasta ahora."),
        L("Do not trust a cookie that is also a floppy disk.", "不要相信一块同时也是软盘的饼干。", "No te fíes de una galleta que también es un disquete."),
        L("The best time to defrag was yesterday. The second best time is now.", "整理磁盘最好的时间是昨天，其次是现在。", "El mejor momento para desfragmentar fue ayer. El segundo mejor es ahora."),
        L("A kingfisher waits patiently, then catches the fish.", "翠鸟耐心等待，然后抓住了鱼。", "El martín pescador espera con paciencia y luego atrapa el pez."),
        L("Your day is 100% less fragmented than yesterday.", "你的这一天比昨天少了 100% 的碎片。", "Tu día está un 100 % menos fragmentado que ayer."),
        L("Say hello to an old friend today.", "今天跟一位老朋友打个招呼吧。", "Hoy saluda a alguien que hace tiempo que no ves."),
        L("Good news is coming by mail. (It's this letter.)", "好消息会通过邮件到来。（就是这封信。）", "Una buena noticia llega por correo. (Es esta carta.)"),
        L("Press Undo on your worries.", "给你的烦恼按一下“撤销”。", "Pulsa Deshacer en tus preocupaciones."),
        L("The pixel you need is right next to the one you have.", "你需要的那个像素，就在你手上那个旁边。", "El píxel que necesitas está justo al lado del que tienes."),
        L("Today, eat the cake. Bugs can wait.", "今天先吃蛋糕。虫子可以等。", "Hoy, cómete el pastel. Los bichos pueden esperar."),
        L("Your Uptime is a little garden. Water it every day.", "你的连续运行天数就像一个小花园，每天浇浇水。", "Tu racha es un pequeño jardín. Riégalo cada día."),
        L("Somewhere, a hamster is running just for you.", "在某个地方，有一只仓鼠正在为你奔跑。", "En algún lugar, un hámster corre solo por ti."),
        L("If at first you don't succeed, press Start Over.", "第一次没成功？那就按“重来”。", "Si al principio no lo logras, pulsa Repetir."),
        L("The calm operating system wishes you a calm day.", "安静的操作系统祝你度过安静的一天。", "El sistema operativo tranquilo te desea un día tranquilo."),
    ]

    // MARK: - notes the pet leaves in Notepad

    static let petNotes: [L] = [
        L("i ate ur README. jk. it tasted like 1996.", "我把你的 README 吃掉了。开玩笑的。尝起来像 1996 年。", "me comí tu README. es broma. sabía a 1996."),
        L("i walked on the keyboard. sorry about the asdfghjkl.", "我在键盘上走了一圈。asdfghjkl 的事，对不起。", "caminé por el teclado. perdón por el asdfghjkl."),
        L("the mouse pointer is not a mouse. i checked.", "鼠标指针不是老鼠。我检查过了。", "el puntero no es un ratón. lo comprobé."),
        L("i hid a crumb in the Trash. dont look.", "我在回收站里藏了一块饼干屑。别看。", "escondí una miga en la Papelera. no mires."),
        L("i played Defrag. now all my snacks are in one place. ur welcome.", "我玩了磁盘整理。现在我所有的零食都放在一起了。不客气。", "jugué a Desfragmentar. ahora todos mis bocadillos están juntos. de nada."),
        L("the screen saver fish did not want to be friends.", "屏保里的鱼不想跟我做朋友。", "los peces del salvapantallas no quisieron ser mis amigos."),
        L("dear diary. napped on a window. it was warm. 10/10.", "亲爱的日记：在窗口上睡了一觉。很暖和。满分。", "querido diario: dormí la siesta en una ventana. calentita. 10/10."),
        L("i can count to 3. 1, 2, snack.", "我会数到 3 了。1，2，点心。", "sé contar hasta 3. 1, 2, bocadillo."),
        L("Y2K bugs are not snacks. i learned this the hard way.", "千年虫不是零食。我是吃了苦头才知道的。", "los bichos Y2K no son bocadillos. lo aprendí por las malas."),
        L("i love u more than cookies. (almost.)", "我爱你胜过爱饼干。（差不多吧。）", "te quiero más que a las galletas. (casi.)"),
        L("i made a song in Tune Box. it was just the drum. many times.", "我在音乐盒里写了一首歌。只有鼓。敲了很多很多下。", "hice una canción en Caja de música. solo era el tambor. muchas veces."),
        L("plz check the taskbar. i am walking there. hi.", "请看看任务栏。我在那儿散步呢。嗨。", "mira la barra de tareas. estoy paseando por ahí. hola."),
    ]
}
