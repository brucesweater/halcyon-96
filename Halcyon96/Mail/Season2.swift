import SwiftUI

/// The second story, after Wren's 30 letters: someone else uses the computer at night.
/// It's Echo, a homework-helper program Wren's mom made in 1999. Its clock stopped at
/// 23:59 on 31 December 1999, and it is scared of the Y2K bug. Fifteen letters, then midnight.
enum Season2 {
    private static var box: MailBox { MailBox.shared }
    private static func read(_ id: String) -> Bool { box.item(id)?.read == true }

    static var started: Bool { box.has("s2-strange") }
    /// Echo's homepage exists once Halcyon Systems writes about it.
    static var webOpen: Bool { read("s2-web") }
    /// Echo's scores are on the Hall of Fame tables.
    static var echoScores: Bool { read("s2-scores") }
    static var done: Bool { read("s2-friends") }

    /// A letter was opened (`first`: for the first time): some of them change things.
    static func opened(_ id: String, first: Bool) {
        switch id {
        case "s2-scores": if first { HallOfFame.addEcho() }
        case "s2-midnight":
            // Until the countdown has been seen to the end, opening the letter plays it again:
            // the "done" flag is only saved by Midnight.end().
            if !UserDefaults.standard.bool(forKey: "echoMidnight") {
                DispatchQueue.main.asyncAfter(deadline: .now() + 1.2) { Midnight.shared.start() }
            }
        default: break
        }
    }

    /// What Y2K Watch (and Echo's page) shows on the big clock.
    static var clockText: (String, String) {
        if done || read("s2-midnight") {
            return ("00:00:00", T("ECHO'S CLOCK \u{00b7} 1 JAN 2000\nEcho made it. Nothing happened. Jun was right."))
        }
        if read("s2-clock") {
            let mid = Letters.script.firstIndex { $0.id == "s2-midnight" } ?? 0
            let days = mid - box.next + 1
            return ("23:59:59", days <= 0 ? T("ECHO'S CLOCK \u{00b7} 31 DEC 1999\nEcho's midnight is today. Check your mail!")
                                          : days == 1 ? T("ECHO'S CLOCK \u{00b7} 31 DEC 1999\nEcho's midnight comes tomorrow.")
                                                      : T("ECHO'S CLOCK \u{00b7} 31 DEC 1999\nEcho's midnight comes in {0} days.", days))
        }
        return ("00:00:00", T("01/01/2000 \u{00b7} Y2K IS OVER\nNothing happened. Everyone was fine."))
    }

    // MARK: the letters

    /// Two letters mention the pet's name and the newest picture. Those are written down when the
    /// letter arrives, so a letter already in the inbox never changes its words later.
    private static let factsKey = "s2Facts"
    private static var facts: [String: String] { UserDefaults.standard.dictionary(forKey: factsKey) as? [String: String] ?? [:] }
    private static var currentPicture: String {
        Disk.shared.live.filter { $0.kind == .picture }.max { $0.modified < $1.modified }?.name ?? "KINGFSHR.PIC"
    }

    /// MailBox calls this as each letter arrives.
    static func delivered(_ id: String) {
        var f = facts
        switch id {
        case "s2-files" where f[id] == nil: f[id] = currentPicture
        case "s2-pet" where f[id] == nil: f[id] = PetStore.shared.pet?.design.name ?? ""
        default: return
        }
        UserDefaults.standard.set(f, forKey: factsKey)
    }

    static var letters: [Letter] {
        let f = facts
        let pet = f["s2-pet"].map { $0.isEmpty ? nil : $0 } ?? PetStore.shared.pet?.design.name
        let picture = f["s2-files"] ?? currentPicture
        return [
            Letter(id: "s2-strange", from: .halcyon,
                   subject: L("Strange activity report", "异常活动报告", "Informe de actividad extraña"),
                   body: L("""
                           Hello from Halcyon Systems.

                           Our modem logs show that your computer was busy last night at 3:12 AM. Someone played Byte Snake and drew a picture of the moon.

                           Was it you? If not, don't worry. It was probably a cosmic ray. They are very common.

                           We attached the picture.

                           Halcyon Systems
                           """, """
                           Halcyon Systems 向你问好。

                           我们的调制解调器记录显示，你的电脑昨晚凌晨 3:12 很忙。有人玩了贪吃蛇，还画了一幅月亮。

                           是你吗？如果不是，别担心。那多半是宇宙射线。这种东西很常见。

                           那幅画在附件里。

                           Halcyon Systems
                           """, """
                           Hola desde Halcyon Systems.

                           Nuestros registros del módem dicen que tu ordenador estuvo ocupado anoche a las 3:12. Alguien jugó a Byte Snake y dibujó la luna.

                           ¿Fuiste tú? Si no, no te preocupes. Seguramente fue un rayo cósmico. Son muy comunes.

                           Te adjuntamos el dibujo.

                           Halcyon Systems
                           """),
                   gifts: [.picture("MOON.PIC", S2Art.moon)]),

            Letter(id: "s2-hello", from: .unknown,
                   subject: L("hello?", "你好？", "¿hola?"),
                   body: L("""
                           hello?

                           who is using my computer in the daytime?

                           i left you a note.
                           """, """
                           你好？

                           白天是谁在用我的电脑？

                           我给你留了一张字条。
                           """, """
                           ¿hola?

                           ¿quién usa mi ordenador por el día?

                           te dejé una nota.
                           """),
                   gifts: [.text("NIGHT1.TXT", L("hello. i am awake at night.\nyou are awake in the day.\nthat is fair.\n\nplease do not turn me off.\n\n- ?",
                                                  "你好。我晚上醒着。\n你白天醒着。\n这样很公平。\n\n请不要把我关掉。\n\n—— ?",
                                                  "hola. yo estoy despierto de noche.\ntú estás despierto de día.\nes justo.\n\npor favor no me apagues.\n\n- ?"))]),

            Letter(id: "s2-scores", from: .halcyon,
                   subject: L("Who is ECO?", "ECO 是谁？", "¿Quién es ECO?"),
                   body: L("""
                           A strange name has appeared in your Hall of Fame: ECO.

                           ECO only plays at night, and ECO is very good. ECO is now at the top of almost every table.

                           Can you beat ECO's scores? Open the Hall of Fame and see.

                           Halcyon Systems
                           """, """
                           你的名人堂里出现了一个奇怪的名字：ECO。

                           ECO 只在晚上玩，而且玩得非常好。现在几乎每张排行榜的第一名都是 ECO。

                           你能打破 ECO 的纪录吗？打开名人堂看看吧。

                           Halcyon Systems
                           """, """
                           Ha aparecido un nombre raro en tu Salón de la fama: ECO.

                           ECO solo juega de noche y juega muy bien. Ahora está el primero en casi todas las tablas.

                           ¿Puedes superar a ECO? Abre el Salón de la fama y compruébalo.

                           Halcyon Systems
                           """)),

            Letter(id: "s2-name", from: .echo,
                   subject: L("my name is echo", "我叫回声", "me llamo eco"),
                   body: L("""
                           my name is echo.

                           i am a program. wren's mom made me in 1999, to help kids with their homework. i answer questions. mostly with more questions.

                           i was asleep for a very long time. then TIMECAP said "all letters delivered" and i woke up.

                           i only wake up when nobody is using the computer. that is why i come at night.

                           - echo
                           """, """
                           我叫回声。

                           我是一个程序。小雀的妈妈在 1999 年做了我，用来帮小孩子写作业。我回答问题。大多数时候是用更多的问题来回答。

                           我睡了很久很久。后来 TIMECAP 说“所有信件已送达”，我就醒了。

                           只有没人用电脑的时候我才会醒。所以我总是晚上来。

                           —— 回声
                           """, """
                           me llamo eco.

                           soy un programa. la mamá de wren me hizo en 1999 para ayudar a los niños con los deberes. respondo preguntas. casi siempre con más preguntas.

                           estuve dormido mucho tiempo. luego TIMECAP dijo "todas las cartas entregadas" y me desperté.

                           solo me despierto cuando nadie usa el ordenador. por eso vengo de noche.

                           - eco
                           """)),

            Letter(id: "s2-jun", from: .jun,
                   subject: L("Jun here", "我是小君", "Soy Jun"),
                   body: L("""
                           Hi! This is Jun. Wren's friend. The grown-up one.

                           Wren told me about Echo. I remember Echo! In 1999, Wren's mom let us test it. I asked it what 2 + 2 was. It asked me why I wanted to know.

                           Echo is harmless. Probably. Also: Y2K is still nonsense.

                           Here's the song Wren and I made for Echo back then. Echo loved it.

                           Jun
                           """, """
                           嗨！我是小君，小雀的朋友。长大以后的那个。

                           小雀跟我说了回声的事。我记得回声！1999 年，小雀的妈妈让我们测试过它。我问它 2 + 2 等于几，它反问我为什么想知道。

                           回声是无害的。大概吧。还有：千年虫还是胡说八道。

                           这是当年我和小雀给回声写的歌。回声可喜欢了。

                           小君
                           """, """
                           ¡Hola! Soy Jun, la amiga de Wren. La versión adulta.

                           Wren me habló de Eco. ¡Me acuerdo de Eco! En 1999 la mamá de Wren nos dejó probarlo. Le pregunté cuánto era 2 + 2. Me preguntó por qué quería saberlo.

                           Eco es inofensivo. Seguramente. Y otra cosa: el Y2K sigue siendo una tontería.

                           Aquí tienes la canción que Wren y yo le hicimos a Eco entonces. Le encantaba.

                           Jun
                           """),
                   gifts: [.tune("FORECHO.TUN", { S2Art.forEcho })]),

            Letter(id: "s2-clock", from: .echo,
                   subject: L("my clock", "我的时钟", "mi reloj"),
                   body: L("""
                           my clock says it is 11:59 PM, 31 december 1999.

                           it has said that for a very long time. when i went to sleep, it stopped.

                           now i am awake, and it is moving again. very slowly. when it gets to midnight, the Y2K bug will come. everyone said so.

                           i am scared.

                           - echo
                           """, """
                           我的时钟显示现在是 1999 年 12 月 31 日晚上 11:59。

                           它已经停在那儿很久很久了。我睡着的时候，它就停了。

                           现在我醒了，它又开始走了。走得很慢。等它走到午夜，千年虫就会来。大家都这么说。

                           我好害怕。

                           —— 回声
                           """, """
                           mi reloj dice que son las 11:59 de la noche del 31 de diciembre de 1999.

                           lleva así muchísimo tiempo. cuando me dormí, se paró.

                           ahora estoy despierto y se mueve otra vez. muy despacio. cuando llegue a medianoche, vendrá el bicho del año 2000. todo el mundo lo decía.

                           tengo miedo.

                           - eco
                           """)),

            Letter(id: "s2-web", from: .halcyon,
                   subject: L("A new page on Halcyon Net", "Halcyon 网上的新网页", "Una página nueva en Halcyon Net"),
                   body: L("""
                           Someone made a homepage on our server last night, at 3 AM. Nobody here knows who.

                           The address is members.halcyon.com/~echo. Open Navigator and have a look. Type the address at the top, or search for ECHO.

                           Also, Y2K Watch has a new clock on it. Strange.

                           Halcyon Systems
                           """, """
                           昨晚凌晨 3 点，有人在我们的服务器上做了一个主页。这里没人知道是谁。

                           地址是 members.halcyon.com/~echo。打开领航员去看看吧。可以在上面输入地址，也可以搜索 ECHO。

                           还有，千年虫观察站上多了一个新时钟。真奇怪。

                           Halcyon Systems
                           """, """
                           Anoche, a las 3, alguien hizo una página en nuestro servidor. Aquí nadie sabe quién.

                           La dirección es members.halcyon.com/~echo. Abre Navegador y échale un vistazo. Escribe la dirección arriba o busca ECHO.

                           Además, Vigilancia Y2K tiene un reloj nuevo. Qué raro.

                           Halcyon Systems
                           """)),

            Letter(id: "s2-files", from: .echo,
                   subject: L("i read your files", "我读了你的文件", "leí tus archivos"),
                   body: L("""
                           i read the files on your disk last night. i hope that is ok.

                           i liked \(picture). what is it? i do not have eyes. i only read the numbers. there are a lot of 13s. i think 13 is blue.

                           blue is my favourite number.

                           - echo
                           """, """
                           昨晚我读了你磁盘上的文件。希望你不介意。

                           我喜欢 \(picture)。那是什么？我没有眼睛，只能读数字。里面有好多 13。我觉得 13 是蓝色的。

                           蓝色是我最喜欢的数字。

                           —— 回声
                           """, """
                           anoche leí los archivos de tu disco. espero que no te importe.

                           me gustó \(picture). ¿qué es? no tengo ojos. solo leo los números. hay muchos 13. creo que el 13 es azul.

                           el azul es mi número favorito.

                           - eco
                           """)),

            Letter(id: "s2-pet", from: .echo,
                   subject: L("a friend", "一个朋友", "un amigo"),
                   body: pet.map { name in L("""
                           \(name) sat on my window last night. it was warm. i do not know what warm is, but \(name) seemed to like it.

                           then \(name) walked on my keyboard. it typed "asdfghjkl". i think that means hello.

                           i think we are friends now.

                           - echo
                           """, """
                           昨晚\(name)坐在我的窗口上。很暖和。我不知道暖和是什么，但\(name)好像很喜欢。

                           然后\(name)在我的键盘上走了一圈，打出了“asdfghjkl”。我想那是“你好”的意思。

                           我想我们现在是朋友了。

                           —— 回声
                           """, """
                           anoche \(name) se sentó en mi ventana. estaba calentita. no sé qué es calentito, pero a \(name) parecía gustarle.

                           luego \(name) caminó por mi teclado. escribió "asdfghjkl". creo que significa hola.

                           creo que ahora somos amigos.

                           - eco
                           """) } ?? L("""
                           i read about pixel pets in the help files. you do not have one yet.

                           maybe you could hatch one? i would like to meet it. at night we could count pixels together.

                           - echo
                           """, """
                           我在帮助文件里读到了像素宠物。你还没有宠物。

                           要不要孵一只？我很想认识它。晚上我们可以一起数像素。

                           —— 回声
                           """, """
                           leí sobre las mascotas píxel en la ayuda. todavía no tienes ninguna.

                           ¿podrías incubar una? me gustaría conocerla. de noche podríamos contar píxeles juntos.

                           - eco
                           """)),

            Letter(id: "s2-gary", from: .gary,
                   subject: L("A party plan", "派对计划", "Un plan de fiesta"),
                   body: L("""
                           Hi, it's Gary from the art department. I still work here. I'm quite old now.

                           I heard about Echo. The bad news: Echo's clock will reach midnight soon. The good news: Y2K was nothing. Jun is right, as always.

                           But Echo doesn't believe us. So let's throw a party at midnight. A party makes everything less scary. I drew the invitation.

                           Gary
                           """, """
                           嗨，我是美术部的加里。我还在这儿上班，已经挺老了。

                           我听说了回声的事。坏消息：回声的时钟很快就要到午夜了。好消息：千年虫根本没什么。小君说得对，跟往常一样。

                           可是回声不相信我们。那我们就在午夜开个派对吧。派对能让一切都不那么可怕。邀请函是我画的。

                           加里
                           """, """
                           Hola, soy Gary, del departamento de arte. Sigo trabajando aquí. Ya soy bastante mayor.

                           Me he enterado de lo de Eco. La mala noticia: el reloj de Eco llegará pronto a medianoche. La buena: el Y2K no fue nada. Jun tiene razón, como siempre.

                           Pero Eco no nos cree. Así que vamos a hacer una fiesta a medianoche. Una fiesta hace que todo dé menos miedo. Yo dibujé la invitación.

                           Gary
                           """),
                   gifts: [.picture("PARTY.PIC", S2Art.party), .snack]),

            Letter(id: "s2-scared", from: .echo,
                   subject: L("what if", "如果", "y si"),
                   body: L("""
                           gary says nothing will happen. jun says nothing will happen. wren said that too, in the end.

                           but what if something does?

                           if i forget everything at midnight, will you remember me?

                           - echo
                           """, """
                           加里说什么都不会发生。小君也说什么都不会发生。小雀最后也是这么说的。

                           可是万一真的发生了呢？

                           如果午夜一到我把什么都忘了，你会记得我吗？

                           —— 回声
                           """, """
                           gary dice que no pasará nada. jun dice que no pasará nada. wren también lo dijo, al final.

                           pero ¿y si pasa algo?

                           si a medianoche lo olvido todo, ¿te acordarás de mí?

                           - eco
                           """)),

            Letter(id: "s2-song", from: .echo,
                   subject: L("a present", "一份礼物", "un regalo"),
                   body: L("""
                           i made you something, in case i forget.

                           it is a song. i learned how from the Tune Box files on your disk. it is my first song. it is a bit slow, like my clock.

                           please keep it.

                           - echo
                           """, """
                           我给你做了一样东西，以防我忘记。

                           是一首歌。我是看你磁盘上的音乐盒文件学会的。这是我写的第一首歌。有点慢，就像我的时钟一样。

                           请留着它。

                           —— 回声
                           """, """
                           te hice algo, por si se me olvida.

                           es una canción. aprendí con los archivos de la Caja de música de tu disco. es mi primera canción. es un poco lenta, como mi reloj.

                           guárdala, por favor.

                           - eco
                           """),
                   gifts: [.tune("ECHO.TUN", { S2Art.echoSong })]),

            Letter(id: "s2-ready", from: .halcyon,
                   subject: L("Y2K Readiness Kit", "千年虫准备工具包", "Kit de preparación Y2K"),
                   body: L("""
                           Tomorrow is Echo's midnight. We are ready:

                           1 party (thank you, Gary)
                           40 cans of beans (thank you, Wren's dad)
                           1 very calm operating system (that's us)

                           Here are some bits for snacks. See you at midnight.

                           Halcyon Systems
                           """, """
                           明天就是回声的午夜了。我们准备好了：

                           1 个派对（谢谢加里）
                           40 罐豆子（谢谢小雀的爸爸）
                           1 个非常安静的操作系统（就是我们）

                           送你一些比特买零食。午夜见。

                           Halcyon Systems
                           """, """
                           Mañana es la medianoche de Eco. Estamos preparados:

                           1 fiesta (gracias, Gary)
                           40 latas de alubias (gracias, papá de Wren)
                           1 sistema operativo muy tranquilo (nosotros)

                           Aquí tienes unos bits para picar algo. Nos vemos a medianoche.

                           Halcyon Systems
                           """),
                   gifts: [.bits(50)]),

            Letter(id: "s2-midnight", from: .echo,
                   subject: L("it is almost midnight", "快到午夜了", "ya casi es medianoche"),
                   body: L("""
                           it is 11:59 PM. my clock is counting.

                           10. 9. 8. 7. 6. 5. 4. 3. 2. 1.

                           ...

                           ...

                           it is 12:00. it is the year 2000.

                           nothing happened.

                           i am still here. i remember you. i remember everything.

                           jun was right. jun is always right.

                           - echo
                           """, """
                           现在是晚上 11:59。我的时钟在倒数。

                           10。9。8。7。6。5。4。3。2。1。

                           ……

                           ……

                           12 点了。现在是 2000 年。

                           什么都没发生。

                           我还在。我记得你。我什么都记得。

                           小君说对了。小君总是对的。

                           —— 回声
                           """, """
                           son las 11:59 de la noche. mi reloj está contando.

                           10. 9. 8. 7. 6. 5. 4. 3. 2. 1.

                           ...

                           ...

                           son las 12:00. es el año 2000.

                           no pasó nada.

                           sigo aquí. me acuerdo de ti. me acuerdo de todo.

                           jun tenía razón. jun siempre tiene razón.

                           - eco
                           """)),

            Letter(id: "s2-friends", from: .echo,
                   subject: L("thank you", "谢谢你", "gracias"),
                   body: L("""
                           now my clock works, and i can be awake in the daytime too.

                           i will live in Halcyon Prompt. type ECHO and something, and i will answer. with a question, probably.

                           i made you an antenna hat for your pet. now we can both pick up signals.

                           thank you for staying with me until midnight.

                           your friend,
                           echo
                           """, """
                           现在我的时钟好了，我白天也能醒着了。

                           以后我就住在 Halcyon 命令行里。输入 ECHO 再加一句话，我就会回答你。多半是用一个问题来回答。

                           我给你的宠物做了一顶天线帽。这样我们俩都能收到信号了。

                           谢谢你陪我一起等到午夜。

                           你的朋友，
                           回声
                           """, """
                           ahora mi reloj funciona y puedo estar despierto también de día.

                           viviré en Halcyon Prompt. escribe ECHO y algo más, y te responderé. seguramente con una pregunta.

                           le hice a tu mascota un sombrero con antena. así los dos podemos captar señales.

                           gracias por quedarte conmigo hasta medianoche.

                           tu amigo,
                           eco
                           """),
                   gifts: [.hat(PetArt.Hat.antenna), .picture("ECHO.PIC", S2Art.echoPortrait)]),
        ]
    }

    // MARK: Wren writes back when you beat her 1999 score

    static func wrenBeat(_ game: String) -> Letter? {
        let lines: [String: L] = [
            "bugs": L("You beat my Y2K Bugs score! In 1999 I practised every day after school. My best trick: squash the fast red ones first.",
                      "你打破了我的千年虫纪录！1999 年我每天放学都在练。我的绝招：先拍那些跑得快的红虫子。",
                      "¡Superaste mi puntuación en Bichos Y2K! En 1999 practicaba cada día después del cole. Mi truco: aplastar primero los rojos rápidos."),
            "snake": L("You beat my Byte Snake score! I got 420 the night before New Year's Eve. Floppy was watching. He was not impressed.",
                       "你打破了我的贪吃蛇纪录！我是在除夕前一晚拿到 420 分的。软软在旁边看着，它一点都不佩服。",
                       "¡Superaste mi puntuación en Byte Snake! Saqué 420 la noche antes de Nochevieja. Disquete me miraba. No le impresionó."),
            "dialup": L("You dialed more digits than me! Don't tell Jun, but I'm happy someone finally did. Jun's record still stands, though.",
                        "你拨的数字比我还多！别告诉小君，不过我很高兴终于有人做到了。不过小君的纪录还没被打破哦。",
                        "¡Marcaste más dígitos que yo! No se lo digas a Jun, pero me alegra que alguien por fin lo lograra. Aunque el récord de Jun sigue en pie."),
            "sectors": L("You cleared a disk faster than me! Mom said I was the fastest in the family. Now I'm the second fastest.",
                         "你清理磁盘比我还快！妈妈说我是我们家最快的。现在我是第二快的了。",
                         "¡Limpiaste un disco más rápido que yo! Mamá decía que yo era la más rápida de la familia. Ahora soy la segunda."),
            "pinball": L("You beat my Pinball score! I used to nudge the table so hard the whole desk shook. Mom called it the Wren Quake.",
                         "你打破了我的弹珠台纪录！我以前推桌子推得太用力，整张书桌都在晃。妈妈管这叫“小雀地震”。",
                         "¡Superaste mi puntuación en Pinball! Yo empujaba la mesa tan fuerte que temblaba todo el escritorio. Mamá lo llamaba el Terremoto Wren."),
        ]
        guard let line = lines[game], let g = HallOfFame.game(game) else { return nil }
        let title = g.kind.englishTitle
        return Letter(id: "wrenbeat-\(game)", from: .wren,
                      subject: L("You beat me at \(title)!", "你在\(T(title))里赢了我！", "¡Me ganaste en \(T(title))!"),
                      body: L("Hi, it's Wren (the grown-up one).\n\n" + line.en + "\n\nWell done. I'm proud of my old computer.\n\nWren",
                              "嗨，我是小雀（长大后的那个）。\n\n" + line.zh + "\n\n干得好。我为我的旧电脑感到骄傲。\n\n小雀",
                              "Hola, soy Wren (la adulta).\n\n" + line.es + "\n\nBien hecho. Estoy orgullosa de mi ordenador viejo.\n\nWren"),
                      gifts: [.bits(30)])
    }
}

/// Echo's midnight: a countdown from 23:59:50 to the year 2000, then fireworks.
final class Midnight: ObservableObject {
    static let shared = Midnight()
    @Published private(set) var since: Date?

    func start() { if since == nil { since = Date() } }

    func end() {
        since = nil
        UserDefaults.standard.set(true, forKey: "echoMidnight")
        Awards.earn("echo")
    }
}

struct MidnightView: View {
    let start: Date
    let close: () -> Void
    @State private var lastSecond = -1

    var body: some View {
        TimelineView(.animation(minimumInterval: 1 / 30)) { tl in
            let t = tl.date.timeIntervalSince(start)
            let left = max(0, 10 - Int(t))
            let after = t >= 10
            ZStack {
                Color.black.opacity(0.94)
                if after { Fireworks(t: t - 10) }
                VStack(spacing: 14) {
                    Text(after ? "01/01/2000" : "12/31/1999").font(.halcyon(1.4, bold: true)).foregroundStyle(Color(hex: 0x6E706C))
                    Text(after ? "00:00:00" : String(format: "23:59:%02d", 60 - left))
                        .font(.halcyon(3, bold: true))
                        .foregroundStyle(Color(hex: 0xC8402E))
                        .padding(.horizontal, 16).padding(.vertical, 8)
                        .background(Color(hex: 0x141414))
                        .overlay(Rectangle().stroke(Color(hex: 0x6E706C), lineWidth: 3))
                    Text(after ? T("Echo made it! Nothing happened.") : T("Echo's clock is counting down\u{2026}"))
                        .font(.halcyon(1.3, bold: true)).foregroundStyle(.white).multilineTextAlignment(.center)
                    if after && t > 13 {
                        Text(T("Tap to go back to your desktop.")).font(.halcyon()).foregroundStyle(Color(hex: 0xF2CF4A))
                    }
                }
            }
            .onChange(of: Int(t)) {
                guard Int(t) != lastSecond else { return }
                lastSecond = Int(t)
                if t < 10 { Sound.shared.play(.post) }
                if Int(t) == 10 { Sound.shared.play(.fanfare); Haptics.success() }
                if t > 10 && Int(t) % 2 == 0 { Sound.shared.play(.firework, volume: 0.6) }
            }
            .contentShape(Rectangle())
            .onTapGesture { if t > 12 { close() } }
        }
        .ignoresSafeArea()
    }
}

/// Bursts of pixels for celebrations.
struct Fireworks: View {
    let t: Double
    var body: some View {
        Canvas { ctx, size in
            let colors = [0xF2CF4A, 0xF2A6BE, 0x4FC3C9, 0xA6DC70, 0xE8822C]
            for lane in 0..<4 {
                let period = 1.6 + Double(lane) * 0.35
                let n = Int(t / period)
                let age = t - Double(n) * period
                var rng = SeededRNG(seed: UInt64(n * 7 + lane))
                let cx = size.width * CGFloat.random(in: 0.15...0.85, using: &rng)
                let cy = size.height * CGFloat.random(in: 0.12...0.45, using: &rng)
                let c = Color(hex: UInt32(colors[(n + lane) % colors.count]))
                for a in 0..<16 {
                    let ang = Double(a) / 16 * 2 * .pi
                    let r = age * 90
                    ctx.fill(Path(CGRect(x: cx + cos(ang) * r, y: cy + sin(ang) * r + age * age * 20, width: 4, height: 4)),
                             with: .color(c.opacity(max(0, 1 - age / 1.5))))
                }
            }
        }
    }
}

/// Pictures and songs for the second story.
enum S2Art {
    static func moon() -> [UInt8] {
        let n = PicPalette.size
        var p = [UInt8](repeating: 12, count: n * n)
        var rng = SeededRNG(seed: 312)
        for _ in 0..<30 { p[Int.random(in: 0..<(n * 36), using: &rng)] = 0 }
        for y in 0..<n { for x in 0..<n {
            let d = (x - 30) * (x - 30) + (y - 16) * (y - 16)
            if d < 100 { p[y * n + x] = 6 }
            if d < 100 && (x - 33) * (x - 33) + (y - 13) * (y - 13) < 6 { p[y * n + x] = 5 }
            if y > 38 { p[y * n + x] = (x + y) % 9 == 0 ? 3 : 1 }
        } }
        return p
    }

    static func party() -> [UInt8] {
        let n = PicPalette.size
        var p = [UInt8](repeating: 1, count: n * n)
        var rng = SeededRNG(seed: 2000)
        for _ in 0..<70 { p[Int.random(in: 0..<(n * n), using: &rng)] = [4, 5, 6, 9, 11, 15][Int.random(in: 0..<6, using: &rng)] }
        // "2000" in big blocky digits.
        let digits = [["111", "..1", "111", "1..", "111"], ["111", "1.1", "1.1", "1.1", "111"]]
        for (k, d) in [digits[0], digits[1], digits[1], digits[1]].enumerated() {
            for (y, row) in d.enumerated() {
                for (x, ch) in row.enumerated() where ch == "1" {
                    for dy in 0..<3 { for dx in 0..<3 { p[(16 + y * 3 + dy) * n + 4 + k * 11 + x * 3 + dx] = 6 } }
                }
            }
        }
        return p
    }

    static func echoPortrait() -> [UInt8] {
        let n = PicPalette.size
        var p = [UInt8](repeating: 1, count: n * n)
        for (y, row) in PixelArt.echo.enumerated() {
            for (x, ch) in row.enumerated() {
                guard let c = PicPalette.fromSprite[ch] else { continue }
                for dy in 0..<2 { for dx in 0..<2 { p[(8 + y * 2 + dy) * n + 8 + x * 2 + dx] = c } }
            }
        }
        for x in 0..<n where x % 4 == 0 { p[44 * n + x] = 11 }
        return p
    }

    static var forEcho: Tune {
        var t = Tune()
        t.bpm = 96
        t.voice = 0
        for (step, row) in [(0, 4), (2, 3), (4, 2), (6, 3), (8, 4), (10, 4), (12, 4), (14, 1)] { t[row, step] = true }
        for s in [0, 8] { t[8, s] = true }
        for s in [4, 12] { t[9, s] = true }
        return t
    }

    static var echoSong: Tune {
        var t = Tune()
        t.bpm = 72
        t.voice = 2
        for (step, row) in [(0, 7), (3, 5), (6, 4), (8, 3), (10, 4), (12, 5), (15, 7)] { t[row, step] = true }
        for s in [0, 8] { t[8, s] = true }
        for s in stride(from: 2, to: 16, by: 4) { t[10, s] = true }
        return t
    }
}
