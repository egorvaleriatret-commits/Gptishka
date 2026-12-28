local CUSTOM_CURSOR=false
local wings={name="Wings",value=false,options={
    {name="Size",kind="slider",min=65,max=140,step=5,value=100,suffix="%"},
    {name="Spread",kind="slider",min=0,max=100,step=1,value=80,suffix="%"},
    {name="Motion",kind="slider",min=0,max=150,step=5,value=100,suffix="%"},
    {name="Physics",value=true},
    {name="Raven",value=false}
}}
-- Полностью локальные эффекты. ЛКМ включает эффект, ПКМ открывает его параметры.
local FX={list={},slots={},pending={},ticks=0}
-- Report the first failure per stage. One optional component must not interrupt paint.
do
    local reported={}
    function FX.safe(stage,fn,...)
        local ok,result=pcall(fn,...)
        if not ok and not reported[stage] then
            reported[stage]=true
            pcall(print,"[Frost] "..stage.." - "..tostring(result))
        end
        return ok,result
    end
end
do
    local function range(name,v,lo,hi,step,suffix)
        return {kind="slider",name=name,value=v,min=lo,max=hi,step=step or 1,suffix=suffix or ""}
    end
    local function choice(name,labels,v)
        return {kind="choice",name=name,value=v or 1,labels=labels,min=1,max=#labels,step=1}
    end
    local function flag(name,v) return {name=name,value=v or false} end
    local function percent(name,v,a,b) return range(name,v,a,b,5,"%") end
    local function add(id,name,options)
        local d={id=id,name=name,options=options,value=false}
        FX[id]=d
        return d
    end
    wings.id="wings"
    FX.wings=wings
    add("scope","Scope",{
        range("Length",196,12,270),range("Gap",8,1,32),range("Width",3,1,6),
        flag("Fade",true),flag("Hide original",true)})
    add("hat","ChinaHat",{
        percent("Size",155,55,250),percent("Height",100,35,280),
        flag("Tassels",true)})
    add("halo","Nimb",{
        percent("Size",125,45,320),percent("Height",130,35,450),
        flag("Orbit",true)})
    add("trail","Trails",{
        choice("Origin",{"Back","Waist","Hat","Feet"}),
        range("Length",70,15,175,5,"%"),percent("Width",165,50,360),flag("Round tip",true),
        flag("Ice gradient",false),flag("Glow",false)})
    FX.catalog={[2]="White Kemono",[3]="Catboy Guest",[4]="Dragon Kemono"}
    add("horns","Horns",{
        percent("Size",100,45,190),percent("Spread",100,40,175),
        percent("Bend",100,0,180),percent("Thickness",100,45,175),
        flag("Ram",false),flag("Glow",true)})
    add("models","CustomModels",{
        choice("Litvin",{"Litvin","White Kemono","Catboy Guest","Dragon Kemono"}),percent("Hat size",100,70,140),flag("Hide gear",true)})
    add("winter","Ambience",{
        percent("Snow",100,0,180),percent("Wind",60,0,180),flag("Snow cover",true),
        flag("Cold light",true),flag("Snowdrifts",true)})
    add("perf","Optimization",{
        flag("Lite effects",true),flag("Particles",true),flag("Small props",true),flag("Shadows",true)})
    -- Границы старых полей оставлены только для совместимости с F1/F2.
    add("grenade","Grenade Helper",{
        range("Speed",62,10,300),range("Gravity",0,0,900,5),
        range("Fuse",0,0,4000,50),range("HE area",16,1,60),
        range("Fire area",10,1,60),flag("Bounces",true),percent("Bounce",45,5,90),percent("Power",100,15,125),percent("Friction",35,0,90)})
    FX.grenade.options[2].zero="Auto"
    FX.grenade.options[3].ms=true
    add("hud","HUD",{
        flag("Top bar",true),flag("Keybinds",true),flag("Under crosshair",true),
        range("Center offset",28,16,150),range("Edge margin",14,4,100),range("FPS smoothing",320,0,800,20," ms"),
        flag("Tint panels",false)})
    FX.hud.value=true
    -- Клан-тег: строка в капсуле через API движка (clantag.*), как в присланной луашке.
    add("clantag","ClanTag",{
        choice("Animation",{"Typewriter","Marquee","Safe (no #)","Static"}),
        range("Delay",30,10,90,5,"%")})
    FX.clantag.value=true
    local function gear(id,name,slot)
        local d=add(id,name,{percent("Size",100,70,130),flag("Glow",true)})
        d.gear=true slot.extra=d
    end
    gear("visor","Visor",FX.scope)
    gear("pouch","Side pouch",FX.grenade)
    gear("bands","Ankle rings",FX.winter)
    add("accs","CustomAccs",{})
    FX.accs.value=true
    for _,d in ipairs({wings,FX.hat,FX.halo,FX.horns,FX.visor,FX.pouch,FX.bands,FX.trail}) do
        d.accessory=true
    end
    -- Анти-аим и резольвер целиком из «SOSSKA HVH AIO v7.3».
    add("antiaim","AntiAim",{
        choice("Manual yaw",{"Off","Left (-90)","Right (+90)","Auto swap L/R"}),
        choice("Manual ref",{"Camera","World"}),
        flag("Keep mod on manual",false),
        choice("Yaw base",{"Push micro-jitter","Backwards + sway","Spin / chaos"}),
        choice("Pitch mode",{"Down (-89)","Defensive flick","Up (89)"},2),
        choice("Desync limit",{"Max 86°","Mid 58°","Asymmetric mix"}),
        choice("Inverter swap",{"Random timing","Fast swap","Normal","Inverted"}),
        flag("Defensive DT shift",true),
        choice("Fake lag",{"Push (6t)","Auto (8t)","High (12t)","Off"}),
        flag("Body yaw",true)})
    add("resolver","Resolver",{
        choice("Mode",{"Push adaptive","Brute cycle","Freestand peek"}),
        choice("Angle sequence",{"Meta 58/86","Desync mix","Jitter fast","Low delta"}),
        flag("State aware",true),
        flag("Animstate assist",true),
        flag("LOS check",true),
        flag("Reset on fast run",true),
        choice("Body aim",{"Smart (no 98 cut)","2 misses body","Always body","Head first"}),
        range("Miss limit",2,1,5),
        flag("Sync built-in",true)})
    -- Перенос из HvH AIO v7.9: авто-стоп и bhop-баст. Профили оттуда не переносим.
    add("autostop","AutoStop",{
        choice("Trigger",{"Target + hitchance","On target","Always on peek"}),
        choice("Brake",{"Snap counter-strafe","Hard brake","Soft slide"}),
        choice("Sensitivity",{"Loose (fast push)","Balanced","Strict (early stop)"}),
        choice("Weapons",{"All weapons","Snipers only","No snipers"}),
        flag("Release after shot",true)})
    -- У этих функций выбор варианта — просто переключение в строке (ЛКМ вперёд, ПКМ назад),
    -- а не окно каталога со плитками, как у стилей аватара.
    for _,d in ipairs({FX.autostop,FX.antiaim,FX.resolver,FX.clantag}) do
        for _,q in ipairs(d.options) do
            if q.labels then q.cycle=true end
        end
    end
    FX.antiaim.combat=true FX.resolver.combat=true
    add("configs","Configs",{})
    FX.configs.actions=true
    for _,id in ipairs({"wings","scope","hat","halo","trail","models","winter","perf","grenade","horns","hud","visor","pouch","bands","antiaim","resolver","clantag"}) do
        local d=FX[id]
        d.paint,d.onColor,d.offColor=0,0,0
        FX.list[#FX.list+1]=d
        for _,p in ipairs(d.options) do p.initial=p.value end
    end
    function FX.opt(d,j) return d.options[j].value end
    function FX.lite() return FX.perf.value and FX.opt(FX.perf,1) end
    function FX.format(d)
        if d.ms and d.value==0 then return "Auto" end
        if d.ms then return string.format("%.2fs",d.value/1000) end
        if d.value==0 and d.zero then return d.zero end
        if d.labels then return FX.tr(d.labels[d.value]) end
        return tostring(d.value) .. (d.suffix or "")
    end
end
-- Переводим только интерфейс. Ключи профилей и имена игроков не зависят от языка.
do
    FX.lang="en"
    FX.words={}
    local ru={
        ["Apply Cashdice preset"]="Применить набор Cashdice",["Undo preset"]="Отменить набор",

        ["Defensive fix"]="Защита от рывков",["Max offset"]="Макс. угол",["Learning rate"]="Обучение",Exploration="Поиск",
        ["NoSpread Resolver"]="Без разброса",["Count unknown misses"]="Неясные промахи",
        ["Log shots"]="Журнал выстрелов",Algorithm="Алгоритм",["Built-in"]="Встроенный",

        General="Общие",Angles="Углы",["Body yaw"]="Тело",Condition="Профиль",
        Global="Общий",Stand="Стоя",Move="Движение",Air="В воздухе",Crouch="Присед",Manual="Вручную",
        Override="Свой профиль",["Yaw mode"]="Режим угла",["Pitch mode"]="Наклон",
        ["Jitter range"]="Разброс",["Left limit"]="Слева",["Right limit"]="Справа",
        ["Small fake"]="Малый угол",["Fake size"]="Величина",["Auto invert"]="Инверсия",
        ["Invert delay"]="Интервал",["Body lean"]="Наклон тела",["Swap sides"]="Менять стороны",
        ["Auto freestand"]="Автовыбор стороны",["Defensive AA"]="Защитный режим",
        ["Def. pitch"]="Наклон",["Def. yaw"]="Поворот",["Fake lag"]="Задержка",["Choke limit"]="Лимит",
        Down="Вниз",Up="Вверх",Zero="Ноль",Menu="Из меню",["By angle"]="По углу",Disabled="Выкл.",
        ["Body enabled"]="Поворот тела",["Copy global"]="Копия общего",["Reset state"]="Сброс профиля",
        ["Use profile"]="Использовать",["Apply preset"]="Применить набор",["Reset angles"]="Сброс углов",

        AntiAim="Анти-аим",Resolver="Резольвер",AutoStop="Авто-стоп",BhopBust="Bhop",
        ClanTag="Клан-тег",Animation="Анимация",Delay="Задержка",
        Typewriter="Печатная машинка",Marquee="Бегущая строка",["Safe (no #)"]="Без решёток",Static="Статично",
        ["Manual yaw"]="Ручной поворот",["Manual ref"]="Опора ручного",
        ["Keep mod on manual"]="Модификатор при ручном",["Yaw base"]="База поворота",
        ["Desync limit"]="Лимит десинка",["Inverter swap"]="Смена инвертора",
        ["Defensive DT shift"]="Сдвиг на дефенсе",["Fake lag"]="Задержка",
        Off="Выкл",["Left (-90)"]="Влево (-90)",["Right (+90)"]="Вправо (+90)",
        ["Auto swap L/R"]="Авто L/R",Camera="Камера",World="Мир",
        ["Push micro-jitter"]="Микро-джиттер",["Backwards + sway"]="Назад + качание",
        ["Spin / chaos"]="Спин / хаос",["Down (-89)"]="Вниз (-89)",
        ["Defensive flick"]="Дефенсив флик",["Up (89)"]="Вверх (89)",
        ["Max 86°"]="Макс 86°",["Mid 58°"]="Средний 58°",["Asymmetric mix"]="Асимметрия",
        ["Random timing"]="Случайно",["Fast swap"]="Быстро",Normal="Обычно",Inverted="Инверсия",
        ["Push (6t)"]="Пуш (6т)",["Auto (8t)"]="Авто (8т)",["High (12t)"]="Высокий (12т)",
        Mode="Режим",["Angle sequence"]="Набор углов",["State aware"]="Учёт состояния",
        ["Animstate assist"]="Помощь анимации",["LOS check"]="Проверка видимости",
        ["Reset on fast run"]="Сброс на бегу",["Body aim"]="Стрельба в тело",
        ["Sync built-in"]="Синхр. со встроенным",
        ["Push adaptive"]="Адаптивный пуш",["Brute cycle"]="Перебор",
        ["Freestand peek"]="Фристенд",["Meta 58/86"]="Мета 58/86",["Desync mix"]="Микс десинка",
        ["Jitter fast"]="Быстрый джиттер",["Low delta"]="Малый угол",
        ["Smart (no 98 cut)"]="Умно (без 98)",["2 misses body"]="В тело после 2",
        ["Always body"]="Всегда в тело",["Head first"]="Сначала голова",
        Trigger="Когда",Brake="Торможение",Sensitivity="Чувствительность",Weapons="Оружие",
        ["Release after shot"]="Отпускать после выстрела",["Skip while bhop"]="Не мешать bhop",
        ["Snap counter-strafe"]="Резкий контр-стрейф",["Hard brake"]="Жёсткий тормоз",
        ["Soft slide"]="Мягкое скольжение",["Loose (fast push)"]="Свободно (быстрый пуш)",
        Balanced="Сбалансировано",["Strict (early stop)"]="Строго (ранний стоп)",
        ["All weapons"]="Все",["Snipers only"]="Только снайперки",["No snipers"]="Без снайперок",
        ["Speed + lag pulse"]="Скорость + лаг-пульс",["Speed boost only"]="Только скорость",
        ["Lag pulse only"]="Только лаг-пульс",["Boost A/D strafes"]="Усилить A/D стрейфы",
        ["Auto jump"]="Авто-прыжок",["Ultra sonic (max)"]="Ультра (макс)",["Super fast"]="Очень быстро",
        ["Hyper flash"]="Гипер-флеш",["Medium (7t)"]="Средний (7т)",["Heavy (10t)"]="Сильный (10т)",
        ["Light (5t)"]="Лёгкий (5т)",["On target"]="По цели",["Always on peek"]="Всегда на пике",
        ["Target + hitchance"]="Цель + хитченс",
        Yaw="Поворот",Pitch="Наклон",
        ["Miss limit"]="Промахи",["Body after"]="В тело после",["Respect manual"]="Ручной приоритет",
        ["Angles and direction"]="Углы и направление",["Target angles"]="Углы цели",
        ["Avatar and outfit"]="Облик и одежда",["Wearable effects"]="Аксессуары",
        ["Stats and keys"]="Статистика и клавиши",["Sight lines"]="Линии прицела",
        ["Snow and lighting"]="Снег и свет",["Throw preview"]="Траектория",
        ["Scene detail"]="Детализация",["Color theme"]="Цвет темы",

        Head="Голова",Face="Лицо",Side="Бок",Legs="Ноги",Visor="Визор",
        ["Side pouch"]="Сумка",["Ankle rings"]="Кольца на ноги",
        CustomAccs="Аксессуары",CustomModels="Модели",
        ["Top bar"]="Верхняя панель",["Tint panels"]="Усилить оттенок",Keybinds="Кейбинды",
        ["Under crosshair"]="Под прицелом",["Center offset"]="Сдвиг от центра",
        ["Edge margin"]="Отступ от края", ["FPS smoothing"]="Плавность FPS",
        Manage="Управление",["Config list"]="Список конфигов",
        Choose="Выбор",["Interface"]="Интерфейс",
        Horns="Рога",Bend="Изгиб",Thickness="Толщина",Ram="Закрученные",
        ["No access"]="Нет доступа",["Unavailable"]="Недоступно",["Unsupported rig"]="Нет скелета",
        ["Timed out"]="Долго грузится",["Ready"]="Готово",["Loading"]="Загрузка",["Static pose"]="Статичная поза",["Local mesh"]="Локальная модель",["Vertex colors"]="Цвет по вершинам",["Lite model"]="Упрощённая модель",["Retry"]="Повторить",
        Combat="Бой",Visuals="Визуал",World="Мир",Misc="Разное",Settings="Настройки",Language="Язык",
        Theme="Тема",Off="Выкл.",STATIC="СТАТИЧНЫЕ",ANIMATED="С АНИМАЦИЕЙ",Effects="Эффекты",Reset="Сброс",
        Speed="Скорость",Glow="Свечение",Opacity="Видимость",Wings="Крылья",Scope="Прицел",ChinaHat="Шляпа",
        Nimb="Нимб",Trails="След",["Custom Models"]="Модели",Ambience="Окружение",Optimization="Оптимизация",
        Configs="Конфиги",["Grenade Helper"]="Гранаты",Size="Размер",Spread="Размах",Motion="Взмахи",Physics="Физика",
        Raven="Ворон",Length="Длина",Gap="Отступ",Width="Ширина",Fade="Затухание",["Hide original"]="Скрыть исходный",
        Height="Высота",Tassels="Кисти",Orbit="Орбита",Origin="Начало",Back="Спина",Waist="Пояс",Hat="Шляпа",Feet="Ноги",
        ["Ice gradient"]="Ледяной градиент",["Round tip"]="Круглый край",Model="Модель",["Full set"]="Комплект",Outfit="Одежда",["Hat only"]="Кепка",
        ["Hat size"]="Голова",["Hide gear"]="Скрыть аксессуары",Style="Стиль",Intensity="Сила",Sparks="Искры",Snow="Снег",
        Wind="Ветер",["Snow cover"]="Снежный покров",["Cold light"]="Холодный свет",Snowdrifts="Сугробы",
        ["Lite effects"]="Лёгкие эффекты",Particles="Частицы",["Small props"]="Мелкие предметы",Shadows="Тени",
        ["HE area"]="Взрыв",["Fire area"]="Огонь",["Effect color"]="Цвет эффекта",Default="Сброс",
        ["Trail origin"]="Начало следа",["Avatar styles"]="Выбор образа",
        Profiles="Профили",Codes="Коды",["Profile name"]="Имя профиля",Save="Сохранить",Sync="Из темы",Load="Загрузить",Saved="Профили",
        ["No saved profiles"]="Пока нет профилей",["Public code"]="Общий код",["Enter code"]="Введите код",
        Import="Импорт",Share="Поделиться",["Anyone with the code can load it."]="Код доступен всем, кто его знает.",
        ["Load successfully"]="Профиль загружен",["Saved locally"]="Сохранено",["Saved for this session"]="Только на этот сеанс",
        ["Invalid profile"]="Некорректный профиль",["Load failed"]="Ошибка загрузки",["Profile not found"]="Профиль не найден",
        ["Profile deleted"]="Профиль удалён",["Deleted for this session"]="Удалено на этот сеанс",["Confirm removal"]="Подтвердите удаление",
        ["Confirm?"]="Точно?",["Remove? Click × again"]="Ещё раз × для удаления",["Click × again to confirm"]="Нажмите × ещё раз",
        ["Reset settings? Click again"]="Для сброса нажмите ещё раз",["Defaults applied"]="Настройки сброшены",
        ["Invalid code"]="Проверьте код",["Code taken"]="Код занят",["No public code"]="Код не найден",["Connection failed"]="Ошибка сети",
        ["Request failed"]="Ошибка запроса",["Check settings"]="Проверьте настройки",["Import failed"]="Ошибка импорта",
        ["Applied + saved"]="Применено и сохранено",["Applied · session only"]="Применено на сеанс",["HTTP unavailable"]="Сеть недоступна",
        ["Try again later"]="Повторите позже",["Sharing…"]="Публикация…",["Loading…"]="Загрузка…",Shared="Опубликован",
        ["1–5 characters · A–Z or 0–9"]="1–5 знаков · A–Z или 0–9",["Name · 1–5 characters"]="Имя · 1–5 символов",
        ["Local backup"]="Старая копия",["Auto fit"]="Автовысота",Classic="Классика",Arcane="Магия",
        ["Press Enter to skip."]="Enter — пропустить",
        ["Trail color"]="Цвет следа",["Profile"]="Профиль",
        ["White Fox · Waiting for file"]="White Fox · Ждём файл",["Built in"]="Встроено",
        }
    function FX.tr(v)
        if FX.lang~="ru" then
            if v=="CustomModels" then return "Custom Models" end
            if v=="CustomAccs" then return "Custom Accs" end
            return v
        end
        if ru[v] then return ru[v] end
        local k,tail=v:match("^(.-)( · .*)$")
        return k and ru[k] and (ru[k]..tail) or v
    end
    function FX.bindText(node,en,key)
        key=key or "Text"
        if ru[en] then FX.words[#FX.words+1]={node,en,key} end
        node[key]=FX.tr(en)
    end
end
local tabs = {
    { name="Combat",   features={FX.antiaim,FX.resolver,FX.autostop} },
    { name="Visuals",  features={FX.models,FX.accs,FX.scope,wings,FX.hat,FX.halo,FX.trail,FX.horns,FX.visor,FX.pouch,FX.bands} },
    { name="World",    features={FX.winter,FX.grenade} },
    { name="Misc",     features={FX.clantag,FX.perf,FX.configs} },
    { name="Settings", features={FX.hud} }
}
FX.release="version 1.0"
local KEY = "RightShift"
local MIN_W, MIN_H = 476, 252
local GAP, DOCK_H, STEP, PAD = 12, 62, 78, 6
FX.dockCount=#tabs-1
local DOCK_W = FX.dockCount*STEP + 2*PAD
local FOOT = GAP+DOCK_H
local win = {x=0,y=0,w=674,h=392}
local min,max,floor,abs = math.min,math.max,math.floor,math.abs
local function round(x) return floor(x+0.5) end
local function clamp(x,a,b) return max(a,min(b,x)) end
local function smooth(t) return t*t*(3-2*t) end
local function move(a,b,s)
    if a<b then return min(a+s,b) end
    return max(a-s,b)
end
local function approach(a,b,rate,dt)
    local v = b+(a-b)*math.exp(-rate*dt)
    if abs(v-b)<0.001 then return b end
    return v
end
local rgb = Color3.fromRGB
local function mix(a,b,t)
    return Color3.new(a.R+(b.R-a.R)*t,a.G+(b.G-a.G)*t,a.B+(b.B-a.B)*t)
end
-- Снимок исходных размеров. Координаты мыши пересчитываются в те же единицы.
local zoom=1
local sizes,collect={},nil
local function ud(a,b,c,d)
    local p=UDim2.new(a,b,c,d)
    if collect then collect[p]={a,b,c,d} end
    return p
end
local function measure(o,pos,size,corner,r,text)
    if collect then
        sizes[#sizes+1]={o=o,pos=collect[pos],size=collect[size],corner=corner,r=r,text=text}
    end
end
local function scaled(p)
    return ud(p[1],round(p[2]*zoom),p[3],round(p[4]*zoom))
end
local function px(n) return round(n*zoom) end
local function xy(x,y) return ud(0,round(x),0,round(y)) end
local left,center,right = Enum.TextXAlignment.Left,Enum.TextXAlignment.Center,Enum.TextXAlignment.Right
local function hex(s)
    return rgb(tonumber(s:sub(1,2),16),tonumber(s:sub(3,4),16),tonumber(s:sub(5,6),16))
end
local ink,edge,panel=hex("090A10"),hex("393845"),hex("171620")
local paper,dim,card=hex("FCFBFF"),hex("B8B8CB"),hex("242530")
local accent,accentLight=hex("ED194B"),hex("FF7182")
local function palette(name,base,tones,period)
    local p={name=name,base=hex(base),colors={},period=period}
    for _,v in ipairs(tones) do p.colors[#p.colors+1]=hex(v) end
    return p
end
-- Акценты адаптированы из WebGradients (Malibu Beach, New Life, True Sunset).
local themes={
    palette("Ruby",   "100F19",{"FF285B","FF94AC","A60944"}),
    palette("Violet", "161422",{"AF72FF","F286FF","6245FA"}),
    palette("Malibu", "0D1A25",{"20CFFF","00F2FE","4FACFE"}),
    palette("Volt",   "121C1A",{"B2F941","E6FF64","43E97B"}),
    palette("Aurora", "101925",{"38F9D7","32B4FF","8063FF","41EDAF"},10),
    palette("Sunset", "20131A",{"FF594E","FFAB2D","FEE140","FA4088"},9),
    palette("Miami",  "1C1127",{"FF3CA4","EF54FB","804CFF","325BFF"},8),
    palette("Prism",  "151624",{"FF3F67","FFA334","B7F84A","22F3D0","299AFF","A868FF","FF45D4"},13)
}
local aliases={Nord="Malibu",Lagoon="Malibu",Matcha="Volt",Amber="Sunset",
    Mocha="Violet",Dracula="Miami",Pulse="Miami",["Night Fade"]="Violet"}
local windowDefault=92
local fxHeight=118
local rowPitch=28
local staticTop,animatedTop=64,202
local staticCount=0
for _,p in ipairs(themes) do if not p.period then staticCount=staticCount+1 end end
local function rowTop(i)
    if i<=staticCount then return staticTop+(i-1)*rowPitch end
    return animatedTop+(i-staticCount-1)*rowPitch
end
local themeHeight=rowTop(#themes)+34
local storageKey="ruby.ui.theme.v2"
local theme={light=false,hiddenDock=false,name="Theme",value=true,index=1,phase=0,expanded=false,level=0,
    speed={name="Speed",value=100,min=0,max=250,step=5,suffix="%"},
    glow={name="Glow",value=60,min=0,max=100,step=1,suffix="%"},
    opacity={name="Opacity",value=windowDefault,min=50,max=100,step=1,suffix="%"},
    changed=true,tiles={}}
tabs[5].theme=theme
-- Zero means automatic placement. Other values contain two normalized 12-bit coordinates.
function FX.readPlacement(value)
    if type(value)=="number" and value>=0 and value<=16777216 and value==floor(value) then return value end
    return 0
end
function FX.restorePlacement(data)
    if type(data)~="table" then data={} end
    theme.hudPos=FX.readPlacement(data.hudPos)
    theme.keysPos=FX.readPlacement(data.keysPos)
end
FX.restorePlacement(nil)
local function loadTheme()
    if not database or not database.read then return end
    local ok,s=pcall(function() return database.read(storageKey) end)
    if not ok or type(s)~="table" then return end
    for i,p in ipairs(themes) do if p.name==(aliases[s.name] or s.name) then theme.index=i break end end
    FX.restorePlacement(s)
    FX.lang=s.lang=="ru" and "ru" or "en"
    theme.light=s.light==true theme.hiddenDock=s.hiddenDock==true
    if type(s.enabled)=="boolean" then theme.value=s.enabled end
    for _,k in ipairs({"speed","glow","opacity"}) do
        local n=s[k]
        local d=theme[k]
        if type(n)=="number" and n==n then d.value=clamp(round(n/d.step)*d.step,d.min,d.max) end
    end
end
loadTheme()
local function saveTheme()
    if not theme.unsaved then return end
    theme.unsaved=false
    if database and database.write then
        pcall(function()
            database.write(storageKey,{hudPos=theme.hudPos,keysPos=theme.keysPos,lang=FX.lang,name=themes[theme.index].name,enabled=theme.value,
                light=theme.light,hiddenDock=theme.hiddenDock,physics=2,speed=theme.speed.value,glow=theme.glow.value,opacity=theme.opacity.value})
        end)
    end
end
local function sample(p,t)
    local n=#p.colors
    local pos=(t%1)*n
    local j=floor(pos)
    return mix(p.colors[j+1],p.colors[(j+1)%n+1],smooth(pos-j))
end
local function selectTheme(index,enabled)
    theme.index,theme.value=index,enabled
    theme.phase,theme.acc=0,0
    theme.changed,theme.unsaved=true,true
end
local function changeEffect()
    theme.changed,theme.unsaved=true,true
end
theme.glow.onChange=changeEffect
theme.speed.onChange=changeEffect
theme.opacity.onChange=function() theme.unsaved=true end
local current,hover,grab = 1,nil,nil
local opened,dead,alpha = false,false,0
local origin,elapsed,duration = 0,0,0
local sw,sh,unit,limitX,limitY = 0,0,1,0,0
local down1,down2 = false,false
local previousUnlock,previousIcon,uis
pcall(function() uis=game:GetService("UserInputService") end)
local gui=Instance.new("ScreenGui")
gui.Name="RubyMenu"
gui.Enabled=false
gui.IgnoreGuiInset=true
gui.ResetOnSpawn=false
gui.DisplayOrder=200
pcall(function() gui.ZIndexBehavior=Enum.ZIndexBehavior.Sibling end)
function FX.invalidate(g)
    while g and not g.dirty do g.dirty=true g=g.parent end
end
FX.alphaMeta={
    __index=function(g,k) if k=="amount" then return g.opacity end end,
    __newindex=function(g,k,v)
        if k=="amount" then
            if g.opacity~=v then g.opacity=v FX.invalidate(g) end
        else rawset(g,k,v) end
    end}
local function group(parent,amount)
    local g=setmetatable({parent=parent,opacity=amount or 1,items={},children={},dirty=false},FX.alphaMeta)
    FX.invalidate(g)
    if parent then parent.children[#parent.children+1]=g end
    return g
end
local scene=group(nil,0)
local function bind(g,obj,prop,opacity)
    obj[prop]=1
    g.last=nil FX.invalidate(g)
    g.items[#g.items+1]={object=obj,key=prop,weight=opacity or 1}
end
local function paintAlpha(g,parentAlpha)
    local a=parentAlpha*g.opacity
    if a==g.last and not g.dirty then return end
    g.dirty=false
    if a==0 and g.last==0 then return end
    if a~=g.last then
        for _,n in ipairs(g.items) do n.object[n.key]=1-a*n.weight end
        g.last=a
    end
    for _,child in ipairs(g.children) do paintAlpha(child,a) end
end
local function corners(obj,r)
    if r>0 then
        local c=Instance.new("UICorner")
        c.CornerRadius=UDim.new(0,r)
        c.Parent=obj
        return c
    end
end
FX.fonts,FX.surfaces={},{}
FX.muted,FX.text,FX.track=dim,paper,edge
local function box(parent,name,pos,size,z,color,r,g,opacity,angle)
    local f=Instance.new("Frame")
    f.Name=name
    f.BorderSizePixel=0
    f.BackgroundTransparency=1
    f.Position,f.Size,f.ZIndex=pos,size,z
    f.Active=false
    f.Selectable=false
    if color then
        f.BackgroundColor3=color
        if name=="Arm" or name=="Cross" or name=="Picker" or name=="Action" or name=="Close" then
            local light=(name=="Arm" or name=="Cross") and hex("454960") or hex("DADEEA")
            FX.surfaces[#FX.surfaces+1]={f,color,light}
        end
        bind(g or scene,f,"BackgroundTransparency",opacity)
    end
    if angle then f.Rotation=angle end
    local corner
    if r and r>0 and not (size.X.Scale==0 and size.X.Offset<=1 or size.Y.Scale==0 and size.Y.Offset<=1) then
        corner=corners(f,r)
    end
    measure(f,pos,size,corner,r)
    f.Parent=parent
    return f
end
local function gradient(f,top,bottom,rotation)
    f.BackgroundColor3=top
    local ok,result=pcall(function()
        local grad=Instance.new("UIGradient")
        local r,g,b=max(top.R,bottom.R,0.001),max(top.G,bottom.G,0.001),max(top.B,bottom.B,0.001)
        grad.Color=ColorSequence.new(Color3.new(top.R/r,top.G/g,top.B/b),Color3.new(bottom.R/r,bottom.G/g,bottom.B/b))
        grad.Rotation=rotation
        grad.Parent=f
        f.BackgroundColor3=Color3.new(r,g,b)
        return grad
    end)
    if ok then return result end
end
local regular,strong
pcall(function()
    -- Montserrat. В старых клиентах остаётся системный Gotham Bold.
    local family="rbxassetid://11702779517"
    regular=Font.new(family,Enum.FontWeight.SemiBold,Enum.FontStyle.Normal)
    strong=Font.new(family,Enum.FontWeight.Bold,Enum.FontStyle.Normal)
end)
local fallbackRegular,fallbackBold=Enum.Font.GothamBold,Enum.Font.GothamBold
pcall(function() fallbackBold=Enum.Font.GothamBlack or fallbackBold end)
local function label(parent,name,value,pos,size,fontSize,color,bold,align,g)
    local t=Instance.new("TextLabel")
    t.Name=name
    t.BackgroundTransparency=1
    t.BorderSizePixel=0
    t.Active=false
    t.Selectable=false
    if FX.inIntro or name=="Value" or name=="Status" or name=="Section" then t.Text=FX.tr(value)
    else FX.bindText(t,value) end
    t.TextColor3=color
    if not FX.inIntro then FX.fonts[#FX.fonts+1]={t,color==dim} end
    t.Font=bold and fallbackBold or fallbackRegular
    local face=bold and strong or regular
    if face then pcall(function() t.FontFace=face end) end
    fontSize=fontSize+(fontSize<=17 and 1 or 0)
    t.TextSize=fontSize
    measure(t,pos,size,nil,nil,fontSize)
    t.TextXAlignment=align or left
    t.Position,t.Size,t.ZIndex=pos,size,8
    bind(g or scene,t,"TextTransparency")
    t.Parent=parent
    return t
end
local holder=box(gui,"Position",xy(0,0),xy(0,0),1)
holder.Visible=false
local root=box(holder,"Window",xy(0,0),xy(win.w,win.h),1)
root.Active=true
local scaler
pcall(function() scaler=Instance.new("UIScale") scaler.Parent=root end)
-- Подложка и контур разделены: прозрачность панели не меняет цвет надписей.
local windowAlpha=group(scene,theme.opacity.value/100)
local function outline(parent,c,weight,width,g)
    local ok,s=pcall(function()
        local line=Instance.new("UIStroke")
        line.Thickness=width
        line.Color=c
        bind(g or scene,line,"Transparency",weight)
        line.Parent=parent
        return line
    end)
    if ok then return s end
end
local function shell(parent,name,bg,r,opacity)
    for i=1,3 do
        local n=1+i*i
        box(parent,"Shadow",xy(-n,2-n*.5),ud(1,2*n,1,2*n),1,hex("04050D"),r+n,opacity,.19/i)
    end
    local face=box(parent,name.."Face",xy(0,0),ud(1,0,1,0),3,bg,r,opacity)
    -- Рамка (UIStroke) больше не создаётся: у окна и дока нет контура.
    return face
end
local background,panelRim=shell(root,"Panel",panel,21,windowAlpha)
local panelGrad=gradient(background,panel,hex("101019"),86)
if panelGrad then panelGrad.Color=ColorSequence.new(paper,hex("E8E9F6")) end
-- Frost nightscape. Static vertical colour profiles form the sky, tree line and reflection.
-- Work is spread over startup. The illustration uses no asset IDs or network requests.
do
    local sky=box(root,"PolarSky",xy(0,0),ud(1,0,1,0),4)
    local veil=group(windowAlpha,.92)
    local stars=group(windowAlpha,.94)
    local glints=group(windowAlpha,.7)
    local skyInk=group(veil,1)
    local sin,cos=math.sin,math.cos
    local seed=7432
    local function random()
        seed=(seed*16807)%2147483647
        return seed/2147483647
    end
    -- Two cached exposures of the same lake. Build both profiles once, off the animation path.
    local count=384
    local profiles={}
    local bands={}
    local function colours(str)
        local result={}
        for value in str:gmatch("%x%x%x%x%x%x") do result[#result+1]=hex(value) end
        return result
    end
    local midnight=colours("0A1021 141C49 3B3483 A567D4 8FDEFF FA87CA 52449D 2F326C 162048 0B1431 788BFF 162458 080E26 9BEFFF")
    local morning=colours("DDEDFF C3DEFF B7DBF9 FFD2C6 FFFDF2 FFC085 B998B6 9393BE 667EAA 385883 FFD495 9CCEEB E0F0FF FFF8DC")
    local blue,aurora,amethyst=hex("7BABFF"),hex("56FAD3"),hex("9872FF")
    local lastTheme
    local mist=group(windowAlpha,0)
    local shadow=box(sky,"SkyFade",ud(0,0,.115,0),ud(1,0,.49,0),6,hex("08102D"),0,mist)
    local shadeOK=pcall(function()
        local kp=NumberSequenceKeypoint.new
        local grad=Instance.new("UIGradient")
        grad.Rotation=90
        grad.Transparency=NumberSequence.new({kp(0,1),kp(.24,.23),kp(.52,0),kp(.76,.43),kp(1,1)})
        grad.Parent=shadow
    end)
    if not shadeOK then shadow.Visible=false end
    function FX.fitSky()
        local compact=clamp((382-win.h)/130,0,1)
        mist.amount=compact*(theme.light and .23 or .42)
        shadow.BackgroundColor3=theme.light and hex("E6F3FF") or hex("08102D")
    end
    local trees={}
    for i=1,count do trees[i]=0 end
    for i=1,152 do
        local center=1+floor(random()*count)
        local x=center/count
        local size=(.016+.104*random()^2)*(.51+.57*abs(x*2-1))
        local spread=math.max(1,round(size*33))
        for d=-spread,spread do
            local j=center+d
            if trees[j] then trees[j]=max(trees[j],size*(1-abs(d)/(spread+.5))*(.8+.2*random())) end
        end
    end
    local function profile(i,step)
        local x=(i-1+step*.5)/count
        local rim=clamp(1-min(x,1-x)*28,0,1)
        local inset=.001+.054*(1-math.sqrt(1-rim*rim))
        local horizon=.766
        local island=.030+.052*abs(2*x-1)^2+.024*sin(15*x+.8)+.014*sin(x*39+.3)
        local ridge=horizon-max(.017,island)-trees[i]
        local far=min(.64+.023*cos(x*18)+.011*sin(44*x)+.009*random(),ridge-.026)
        local wisp=min(far-.073,.398+.085*sin(x*8.6-.42)+.029*sin(x*23)+.010*sin(x*47-.2))
        local strength=.64+.25*sin(16*x-.8)+.08*cos(200*x)+.10*random()
        local sun=math.exp(-((x-.816)^2)*42)
        local ripple=.035*sin(x*91)+.025*sin(x*37)
        local function sequence(c,day)
            local stops={}
            local function stop(y,col)
                stops[#stops+1]=ColorSequenceKeypoint.new(clamp((y-inset)/(1-inset*2),0,1),col)
            end
            local glow=mix(c[4],c[6],sun*.7)
            local wave=day and mix(c[3],c[5],.29+.59*sun) or mix(blue,aurora,.5+.49*sin(12*x+.2))
            local rimLight=mix(c[7],c[5],sun*(day and .53 or .21))
            local sunset=mix(c[11],c[14],sun*.57)
            local near=mix(c[9],c[10],.55+.33*sin(x*47))
            stop(0,c[1])
            stop(.205,mix(c[1],c[2],.72))
            stop(wisp*.83,mix(c[2],wave,day and .16 or strength*.11))
            stop(wisp,mix(c[2],wave,day and .3 or strength*.81))
            stop(wisp+.018,mix(c[2],wave,day and .37 or strength*.3))
            stop(wisp+.063,mix(c[3],glow,day and (.08+.13*sun) or (.12+.25*sun)))
            stop(far-.002,mix(glow,c[5],.12+.53*sun))
            stop(far,rimLight)
            stop(ridge-.003,mix(c[8],c[7],.29+.21*sun))
            stop(ridge,near)
            stop(horizon-.013,c[10])
            stop(horizon-.004,mix(c[10],c[11],.27))
            stop(horizon,mix(sunset,c[14],.45))
            stop(horizon+.005,c[9])
            stop(horizon+.011,mix(near,c[11],.25))
            stop(.785+(horizon-ridge)*.19,mix(c[12],c[10],.59))
            stop(.843,mix(c[12],sunset,.38+.38*sun+ripple))
            stop(.900,mix(c[12],glow,.08+.27*sun+ripple))
            stop(1,c[13])
            return ColorSequence.new(stops)
        end
        if step>1 then
            local colors=theme.light and morning or midnight
            local function band(a,b,from,to)
                local node=box(sky,"SkyBand",ud((i-1)/count,0,a,0),ud(step/count,0,b-a,0),4,colors[from],0,skyInk)
                local grad=gradient(node,colors[from],colors[to],90)
                bands[#bands+1]={node=node,grad=grad,from=from,to=to}
            end
            band(inset,wisp,1,3)
            band(wisp,far,3,4)
            band(far,ridge,7,8)
            band(ridge,horizon,9,10)
            band(horizon,1-inset,11,13)
            return
        end
        local dark,bright=sequence(midnight,false),sequence(morning,true)
        local grad=Instance.new("UIGradient")
        grad.Color=theme.light and bright or dark
        grad.Rotation=90
        local col=box(sky,"SkyColumn",ud((i-1)/count,0,inset,0),ud(1/count,0,1-inset*2,0),4,rgb(255,255,255),0,skyInk)
        grad.Parent=col
        profiles[i]={grad,dark,bright}
    end
    local rays={}
    local starsAt={}
    local clock,acc=0,0
    local beams={}
    local function buildAurora()
        local kp=NumberSequenceKeypoint.new
        local fade=NumberSequence.new({kp(0,1),kp(.29,1),kp(.38,.95),kp(.52,.63),
            kp(.62,.28),kp(.656,.07),kp(.685,.63),kp(.79,1),kp(1,1)})
        local sheet=group(windowAlpha,1)
        for i=1,88 do
            local x=(i-.5)/88
            local alpha=sin(math.pi*x)^.52*(.72+.28*cos(x*71)^2)
            local tone=mix(blue,aurora,.53+.44*sin(12*x+.5))
            local grad=Instance.new("UIGradient")
            grad.Rotation=90 grad.Transparency=fade
            grad.Color=ColorSequence.new(amethyst,aurora)
            local col=box(sky,"Aurora",ud((i-1)/88,0,.063,0),ud(1/88,0,.61,0),5,tone,0,sheet,alpha)
            beams[i]={gradient=grad,x=x,column=col}
            grad.Parent=col
        end
        FX.rays=sheet
    end
    function FX.liveSky(dt)
        if not FX.rays then return end
        local power=theme.glow.value*.01
        local k=theme.speed.value*.01
        local opacity=power*(theme.light and .14 or .97)
        local changed=FX.rays.amount~=opacity
        if changed then FX.rays.amount=opacity end
        if opacity<=0 then return end
        acc=acc+min(.1,dt)
        -- 12 Гц читались как «просадка фпс»: северное сияние двигаем почти покадрово.
        -- При просадке кадра шаг автоматически режется, чтобы не добивать fps.
        local skyRate=FX.quality>=2 and 1/18 or (FX.quality>=1 and 1/28 or 1/40)
        if not changed and (acc<skyRate or k==0) then return end
        clock=clock+min(acc,.1)*k
        acc=0
        local phase=clock
        for _,beam in ipairs(beams) do
            local x=beam.x
            local wave=.102*sin(10.3*x+.29+phase*.54)+.049*sin(19*x+.61-phase*.77)
                +.015*sin(27*x+phase*.92)+.031*cos(4*x-.37*phase)
            beam.gradient.Offset=Vector2.new(0,wave-.084)
        end
        for i,layer in ipairs(starsAt) do
            layer.amount=.74+.25*sin(phase*(1.15+.14*i)+i*2.7)
        end
        for i,r in ipairs(rays) do
            local dx=round((.7+1.6*i)*sin(phase*(.44+i*.18)+i*4.2))
            if dx~=r.x then r.x=dx r.host.Position=xy(dx,0) end
        end
    end
    local disk,halo
    local function sparkle()
        if not (shadeOK and ColorSequence and pcall(buildAurora)) then
            for _,beam in ipairs(beams) do beam.column.Visible=false end
            beams={}
            -- Low-detail clients still animate reflected light and the three groups of stars.
            FX.rays=group(windowAlpha,1)
        end
        for i=1,3 do
            starsAt[i]=group(stars,1)
            rays[i]={host=box(sky,"Wake",xy(0,0),ud(1,0,1,0),5)}
        end
        for i=1,82 do
            local x=.035+random()*.93
            local y=.26+random()*.32
            local size=i%7==0 and 2 or 1
            local a=.36+.64*random()
            local g=i%5==0 and starsAt[i%3+1] or stars
            box(sky,"NorthStar",ud(x,0,y,0),xy(size,size),5,paper,1,g,a)
            if i%10==0 then
                box(sky,"Ray",ud(x,-3,y,0),xy(7,1),5,paper,0,g,.63)
                box(sky,"Ray",ud(x,0,y,-4),xy(1,9),5,paper,0,g,.71)
            end
        end
        local sun=group(windowAlpha,.99)
        halo=box(sky,"Halo",ud(.816,-46,.456,-46),xy(92,92),5,hex("CCFAFF"),46,sun,.045)
        for i=1,6 do
            local w=round(84-6*i)
            box(halo,"Bloom",xy(46-w*.5,46-w*.5),xy(w,w),5,paper,w/2,sun,.018+.009*i)
        end
        disk=box(halo,"Moon",xy(26,26),xy(40,40),6,paper,20,sun,.99)
        gradient(disk,hex("FFFFFF"),hex("D4EEFF"),90)
        for i=1,54 do
            local x=.035+random()*.91
            local y=.78+random()*.169
            box(rays[i%3+1].host,"Ripple",ud(x,0,y,0),xy(3+random()*17,1),5,paper,1,glints,.10+.29*random())
        end
        for i=1,18 do
            local w=round(4+random()*(28-i))
            box(rays[i%3+1].host,"Moonlight",ud(.816,-w*.5+(random()-.5)*17,.777+.008*i,0),xy(w,1),6,paper,0,glints,.82-.036*i)
        end
    end
    local cursor,step=1,ColorSequence and ColorSequenceKeypoint and 1 or 4
    function FX.skyColor()
        local power=theme.glow.value*.01
        local day=theme.light
        veil.amount=.91+.085*power
        stars.amount=day and .24 or .97
        glints.amount=day and .85 or .75
        if lastTheme~=day then
            lastTheme=day
            FX.fitSky()
            for _,p in ipairs(profiles) do p[1].Color=day and p[3] or p[2] end
            local c=day and morning or midnight
            for _,b in ipairs(bands) do
                if b.grad then
                    b.node.BackgroundColor3=rgb(255,255,255)
                    b.grad.Color=ColorSequence.new(c[b.from],c[b.to])
                else b.node.BackgroundColor3=mix(c[b.from],c[b.to],.46) end
            end
        end
        if disk and FX.sunlit~=day then
            FX.sunlit=day
            disk.BackgroundColor3=day and hex("FFF3CD") or hex("F6FDFF")
            halo.BackgroundColor3=day and hex("FFD089") or hex("CCFAFF")
        end
    end
    function FX.loadSky()
        for i=1,16,step do
            if cursor>count then
                if step>1 then lastTheme=nil end
                sparkle() FX.skyColor() FX.loadSky=nil return
            end
            local ok=pcall(profile,cursor,step)
            if not ok then
                skyInk.amount=0 profiles={}
                if step==1 then
                    skyInk=group(veil,1)
                    cursor,step=1,4
                else
                    sparkle() FX.skyColor() FX.loadSky=nil
                end
                return
            end
            cursor=cursor+step
        end
    end
end

local title=label(root,"Section",tabs[1].name,xy(59,10),xy(180,32),19,paper,true)
local dock=box(root,"Island",ud(.5,-round(DOCK_W/2),1,GAP),xy(DOCK_W,DOCK_H),10)
dock.Active=true
FX.dockAlpha=group(scene,1)
FX.dockGlass=group(windowAlpha,1)
local dockFace,dockRim=shell(dock,"Dock",card,21,FX.dockGlass)
local dockGrad=gradient(dockFace,paper,hex("DFE7FF"),68)
-- Авторские маски интерфейса. Запасной набор для клиентов без EditableImage.
local masks={
[[
00000000088000000000
000000000ee000000000
000000082cc280000000
0000131edddde1310000
00406f13effe31f60400
07fb5f503ee305f5bf70
02bfff900dd009fffb20
0017ffe8dffd8eff7100
00cffcdfe66efdcffc00
0045104f6ba6f3015400
0045103f6aa6f4015400
00cffcdfe66efdcffc00
0017ffe8dffd8eff7100
02bfff900dd009fffb20
07fb5f503ee305f5bf70
00406f13effe31f60400
0000131edddde1310000
000000082cc280000000
000000000ee000000000
00000000088000000000
]],
[[
00000000000000000000000000
00000000000000000000000000
00000000000000000000000000
00562000000000000000003600
001efd910000000000004bf600
0005fffb10000000001cfff100
0000afffb100000001cfffa000
00001bfffb1000001bfffc1000
000001bfffb10000bfffc10000
0000001bfffb100afffc100000
00000001bfffb109ffc1000000
0000004b4bfffb109db3000000
0000009fe4bfffb15ff7000000
0000002dfe6cfffdffc1000000
00000002dfffcffffc10000000
000000004fff4cfff500000000
00000003efffaffffe40000000
0000003efe48ffc3dfe4000000
000003efe309fc102dfe400000
00cc5efe3001610002dfe48900
01efffe300000000002dffff20
006fff50000000000002fffa00
008fffc0000000000008fffb00
00186ec0000000000009f99400
00000100000000000000200000
00000000000000000000000000
]],
[[
00000000000000000000000000
00000000000000000000000000
00000000000000000000000000
00000000000000000000000000
00000000026899862000000000
00000005cffffffffc50000000
000001bfffffddfffffb100000
00003dfffd610016dfffd20000
0002dfffb10011001bfffd2000
000cfffd1000550001dfffc000
008ffff60000cc00006ffff800
02fffff10008ff70001fffff20
0affffd015bffffb510dffffa0
0affffd015bffffa510dffff90
02effff10008ff70001ffffe20
007ffff60000cb00006ffff700
000bfffd1000550001dfffb000
0001dfffb10011001bfffc1000
00002cfffd610016dfffc20000
000001afffffddfffffa100000
00000004bffffffffb40000000
00000000026899862000000000
00000000000000000000000000
00000000000000000000000000
00000000000000000000000000
00000000000000000000000000
]],
[[
00000000000000000000000000
00000000000000000000000000
00000000000133200000000000
0000000017cffffea400000000
00000005efffffffffa1000000
0000008ffffffffffffd200000
000006ffffffffffffffebdc50
00002fffffffffffffffffdfe0
0000afffffffffffffffff5fc0
0001fffffffffffffffffbdf40
0005ffffffffffffffff8df700
0008ffffffffffffffd6df8000
0008ffffffffffffe88ff89000
0009fffffffffff95dfd9fa000
005fffffffffe86cffabff6000
03eedfffffb78effaaffff1000
0df47fd989dffe99fffff90000
3fb369bfffea8bffffffd10000
2efffffc989efffffffe300000
0388741affffffffffd3000000
000000029fffffffe710000000
00000000015899740000000000
00000000000000000000000000
00000000000000000000000000
00000000000000000000000000
00000000000000000000000000
]],
[[
00000000000000000010000000
00000000000000000043000000
00004666520000000097000000
000bfffffe40000002ee100000
006fffffffe000001bffa00000
009ffffffff20003cffffb2000
009ffffffff203affffffffa20
009ffffffff20006effffd5000
009ffffffff200002dffc10000
006fffffffe0000003fe200000
000afffffe40000000a9000000
00003666510000000053000000
00000000000000000010000000
00000000000000000000000000
00004566520000004888730000
0008aaaaaa40000affffff7000
004aaaaaaaa0004ffffffff200
006aaaaaaaa1007ffffffff400
006aaaaaaaa2007ffffffff400
006aaaaaaaa2007ffffffff400
006aaaaaaaa1007ffffffff400
003aaaaaaa90003fffffffe100
0006aaaaa9200007fffffe4000
00001333200000001444310000
00000000000000000000000000
00000000000000000000000000
]],
[[
00000000000000000000000000
000000000007aa700000000000
00000000002ffff20000000000
00000130006ffff60002100000
00002dfa58effffe85afd20000
0001dffffffffffffffffd1000
0002ffffffffffffffffff3000
0000affffffffffffffffb0000
00005fffffe7447efffff50000
00008ffffb100001bffff80000
0026efffe10000001efffe6200
07ffffff7000000008ffffff70
0affffff4000000004ffffffa0
0affffff4000000004ffffffa0
07ffffff7000000008ffffff70
0026efffe10000001efffe6200
00008ffffb100001bffff80000
00005fffffe8448efffff50000
0000affffffffffffffff90000
0003ffffffffffffffffff2000
0001dffffffffffffffffd1000
00002dfa58effffe85afd20000
00000120006ffff60003100000
00000000002ffff20000000000
000000000007aa700000000000
00000000000000000000000000
]],
[[
00000000044000000000
000000000dd000000000
000000000dd000000000
000ca0000cc0000ac000
000afa00011000afa000
0000af10144101fa0000
00000107effe70100000
0000007ffffff7000000
000001effffffe100000
4ddc14ffffffff41cdd4
4ddc14ffffffff41cdd4
000001effffffe100000
0000007ffffff7000000
00000107effe70100000
0000af10144101fa0000
000afa00011000afa000
000ca0000cc0000ac000
000000000dd000000000
000000000dd000000000
00000000044000000000
]],
[[
00000000000000000000
00000015100000000000
000006eb000000500000
0000aff5000004b00000
000afff200002df70000
006ffff00017efffb300
00dffff100018ffd3000
03fffff4000008e20000
07fffff8000001800000
08fffffe100000100000
08ffffffb00000000000
06fffffffa1000000000
02ffffffffd610000520
00cffffffffffcbcee00
004ffffffffffffff600
0008ffffffffffffa000
00008ffffffffff90000
000003cffffffc500000
00000002688630000000
00000000000000000000
]],
[[
000000000000000000
000000000000000000
193000000000000392
3ff500000000004ef4
2eff7000000007fff3
0e98f90000009f97f1
0da07fc2001bf808e0
0cd005fd11df600cd0
06fc405f33f503cf70
009ff73f33f37ffa00
004fc73f33f37cf500
000eb03f33f30af100
0006fd8f33f9ef7000
00003bff33ffb30000
0000005b21b4000000
000000000000000000
000000000000000000
000000000000000000
]],
[[
000000008800000000
00000000cd00000000
00000002cd20000000
000004cffffc400000
00006fd6de6df60000
0003fa0088009f4000
000cd00000000cd000
001f5000000004f200
8bcfc800cc107cfdc8
8ddfd800cd108dfdc9
002f5000010004f200
000cd00000000cd000
0004f90078008f4000
00006fc5dd5cf70000
000004cffffd500000
00000003dd30000000
00000000cc00000000
000000008900000000
]],
[[
000000000000000000
000000000000000000
000000008800000000
0000000affa0000000
000001bfeafb100000
00001cff906fc20000
0002dedd1005fd3000
003ee7f400004ee400
04ee2790000003df50
3fe300000000002ef4
1afeb86544568befa2
0049effffffffebe10
00005f434434f51f10
00002f800007f13f10
000009f7116f903b10
000000affffa100000
000000037830000000
000000000000000000
]],
[[
000000000000000000
000000234432000000
0005beffffffeb5000
02cfda755457adfd30
1dd400000000003dd1
2f90000000000008f2
08fb5200000025bf80
006dffedccdeffd600
000137acccca731000
00bc0000750000bc00
00af1006fd6001fb00
005f7004cd4006f500
000de20034002ed000
0004fd300002cf4000
00005ffa77aff60000
000003affffb300000
000000013310000000
000000000000000000
]],
[[
000000000000000000
000000287100000000
000003fffb00000000
000003b26f30068300
000000003f50cfff50
2bbbbbccfe10a51cd0
2cdddddca3000006f2
0000000000000009f1
007cbbbbcbbbbcdf70
008ddddddddddcb500
000000000000000000
2bbbbbbbbbb8200000
2cccdddddddfd20000
000000000003f70000
000000003a11f70000
000000003feee20000
0000000003aa300000
000000000000000000
]],
[[
000000000000000000
000005500004600000
0005dfd0000dfd6000
05dfdaf5005facfd60
3fd600cfccfc105df4
2f800018dd810007f2
0dc031000000130be0
0afdfa0034009fdfb0
06ebeb00bc00aebe60
0010eb1deee1ae0100
0000eb07dd71ae0000
0000eb008900ae0000
0000eb000000ae0000
0000eb000000ae0000
0000db111111ae0000
0000dffffffffe0000
000059999999950000
000000000000000000
]],
[[
000000003300000000
00000000cc00000000
00000012cc21000000
0000003eeee3000000
02717605ff60680720
04fedb00cc00bddf40
002bff50cc04efc300
003dccfadd9fdcd400
0012005effe6102100
0012005effe5001100
003dccfacdbfcbd400
002cff50bd05ffc200
03fecc00bd00beef40
02817704ef50681820
0000003eeef3000000
00000013bc31000000
00000000cd00000000
000000003400000000
]],
[[
000000000000000000
000000000000000000
000000001100000000
0000028dffd8300000
00007ffebbdff80000
0008fc400004bf9000
005fb10000007ff500
00de10000005f9de00
03f80000003fb08f40
06f4000001dd104f70
07f300005be3002f80
06f40006ff80003f70
03f80006ff60008f40
017300006700002710
000000000000000000
000000000000000000
000000000000000000
000000000000000000
]],
[[
000000000000000000
000006abbbb7000000
00000cfddddf800000
00000cc00008f80000
00000bc442008f8000
00002dffffb308f800
0003ed7556ef408f80
001dd10bc01ce10880
006f200bd001f70000
00cc6bbeebb7bc0000
00da7ddefdd79e0000
00cc000bc000bc0000
007f200cd002f80000
001ec107800be10000
0004fd6226df400000
00003cffffc3000000
000000255200000000
000000000000000000
]],
[[
000000000000000000
000178111117811000
007effffffffffe800
01fbce88888dd8bf10
01f6ad00000cc06f10
01f7ad00000cc07f10
01f7afbbbbbfc07f10
01f75cdddddc707f10
01f800000000007f10
01f800000000007f10
01f806bbbbbb607f10
01f80cfddddfd07f10
01f80cc0000bd07f10
01f70cc0000bd06f10
01fb7dd7777de7bf10
008ffffffffffff800
000118811118811000
000000000000000000
]],
[[
000000000000000000
054000000000000460
1fb000000000000af1
4fc000000000000bf5
7ff300000000002ef8
8ffb0000000000bffa
9e7fa10000000af7eb
8f0afd300003cfb0f9
6fce7ef6005fe7dcf7
2fe302bf32fc202df3
0bd0007f21f8010dc0
03f900db00ae008f40
008f72fa999f47f900
0009fefffeffff9000
00006dc3003cd50000
000000000000000000
000000000000000000
000000000000000000
]],
[[
000000000000000000
000000000000000000
005888888888888500
05ffffffffffffff60
08f200000000001f90
08f07bbbbbbbb70f80
08f08dddddddd80f80
08f100000000000f80
08f07bbb8000000f80
08f08ddd8000001f80
08f000000000000f80
07f777777777777f80
02dffffffffffffd30
000111111111111000
000000000000000000
000007bbbbbb800000
000007cccccc800000
000000000000000000
]],
[[
000000000000000000
000000000000000000
000000000000000000
000000000000000000
06bbbbbbbbbbbbbb60
0bfcddddddddddcfc0
08e000000000000e90
06f17bb80000001f70
04f37dd80000003f50
02f600007800005f30
01f80008ff80007f10
00dfcccf88fdccee00
006bccc8007cccb700
000000000000000000
000000000000000000
000000000000000000
000000000000000000
000000000000000000
]],
[[
000000000000000000
000006abbbba600000
00000cfddddfd00000
00000cc0000bc00000
00011cc1111bd11000
05effffffffffffe60
0ec788888888887bf1
1ea100000000001af2
1effb40000004bffe2
1f97efd6785dfe78f1
1f8015cffffc6107f1
1f800003ee400007f1
1f80100088000107f1
1f70000000000006f1
1ec777777777777bf1
06effffffffffffe60
001111111111111100
000000000000000000
]],
[[
000000000000000000
006bbbbbba60000000
00dfdddddfd0000000
00ea00000bd0000000
00f800000bd0000000
01fdbbbbbec0000000
02fdddddcec0000000
03f500000bd1000000
04f4000006fe500000
05f30000003cfb3000
06f1000000005df700
07fbbbbbbbbbacfe10
08fddddddddddccf30
0ad000000000001f70
0bfccccccccccccfb0
06bccccccccccccb70
000000000000000000
000000000000000000
]],
[[
000000001100000000
0000005beec5000000
000008fd98df800000
00004f800008f50000
0000cd000000cd0000
0001f80000007f1000
0001f80000007f1000
0000cd000000cd0000
00005f800007f60000
000008fd88cf900000
0000005ceec5000000
000001234432200000
00028ffffffff92000
006ff95555559ff700
01eb2000000002bf10
09f200000000001fa0
088000000000000880
000000000000000000
]],
[[
000000002200000000
00000000cd00077000
00000003ff407ff800
00000009ffa08ff800
0000000e98f1088000
0000005f32f5000000
000016ed00de710000
0039ffb4003bff9300
2bff8200000028ffc2
2cffa410000149ffc2
0027dfe6006efe8300
000003ce00ec400000
0000003f43f4000000
0000000ea9e0000000
00000008ff90000000
00000003ff30000000
00000000cd00000000
000000002200000000
]]
}
local icons={}
local function makeIcon(parent,id,pos,c)
    local n=id==1 and 22 or id==6 and 16 or id>8 and 18 or id>6 and 20 or 26
    local host=box(parent,"Glyph",pos,xy(n,n),6)
    local ic={host=host,parts={},color=c}
    icons[id]=ic
    return ic
end
-- Маски 2× для экранов с высокой плотностью. При отсутствии EditableImage
-- используются обычные маски и полупрозрачные отрезки без внешней загрузки.
local hd={
[[
0000000000000000000440000000000000000000
0000000000000000008ff8000000000000000000
000000000000000000effe000000000000000000
000000000000000000cffc000000000000000000
0000000000000012008ff8002100000000000000
00000000000002ef808ff808fe20000000000000
00000000000005fff88ff88fff50000000000000
00000000028301cfffeffefffc10382000000000
000000000dfe101cffffffffc101efd000000000
000287000dff5001cffffffc1005ffd000782000
000dffc109ff90001cffffc10009ff901cffd000
000ffffe65ffd00001cffc10000dff56effff000
0008fffffdfff200008ff800002fffdfffff8000
000016effffff60001cffc10006ffffffe710000
00000018fffffb106effffe601bfffff81000000
0000027befffffedffffffffdefffffeb7200000
00007fffffffffffffe77efffffffffffff70000
0000bffffea67ffff815518fffe76aeffffb0000
00004cb7300008ffa01dd10aff7000037bc40000
00000000000007ffa5dffd5aff70000000000000
00000000000007ffa5dffd5aff70000000000000
00004cb7300007ffa01dd10aff7000037bc40000
0000bffffea67efff815518ffff76aeffffb0000
00007fffffffffffffe77efffffffffffff70000
0000027befffffedffffffffdefffffeb7200000
00000018fffffb106effffe601bfffff81000000
000016effffff60001cffc10006ffffffe610000
0008fffffdfff200008ff800002fffdfffff8000
000ffffe65ffd00001cffc10000dff56effff000
000dffc109ff90001cffffc10009ff901cffd000
000287000dff5001cffffffc1005ffd000782000
000000000dfe101cffffffffc101efd000000000
00000000028301cfffeffefffc10382000000000
00000000000005fff88ff88fff50000000000000
00000000000002ef808ff808fe20000000000000
0000000000000012008ff8002100000000000000
000000000000000000cffc000000000000000000
000000000000000000effe000000000000000000
0000000000000000008ff8000000000000000000
0000000000000000000440000000000000000000
]],
[[
0000000000000000000000000000000000000000000000000000
0000000000000000000000000000000000000000000000000000
0000000000000000000000000000000000000000000000000000
0000000000000000000000000000000000000000000000000000
0000000000000000000000000000000000000000000000000000
0000000000000000000000000000000000000000000000000000
0000330000000000000000000000000000000000000000130000
00001eeb73000000000000000000000000000000000028e50000
000005ffffd95100000000000000000000000000003affe10000
000000affffffe200000000000000000000000005cffff900000
0000002effffffd200000000000000000000005dffffff400000
00000006fffffffe2000000000000000000004fffffffe000000
00000000bfffffffe20000000000000000003efffffff9000000
000000002dfffffffd200000000000000003efffffffe3000000
0000000002dfffffffe2000000000000003efffffffe40000000
00000000002dfffffffe20000000000002efffffffe400000000
000000000002dfffffffe200000000002dfffffffe4000000000
0000000000002dfffffffe2000000002dfffffffe40000000000
00000000000002dfffffffe20000001dfffffffe400000000000
000000000000002dfffffffd200001cfffffffe4000000000000
0000000000000002dfffffffe20000bffffffe40000000000000
00000000000000002dfffffffe20000bffffe400000000000000
000000000000027712dfffffffe20000bfffa710000000000000
0000000000001dffd22dfffffffe20000bfeffb0000000000000
0000000000004ffffd22dfffffffd20004effff1000000000000
0000000000002fffffd22dfffffffe204effffe0000000000000
00000000000007fffffd22dfffffffe5efffff40000000000000
000000000000007fffffd69efffffffffffff400000000000000
0000000000000007ffffffffefffffffffff4000000000000000
00000000000000007fffffff9dfffffffff40000000000000000
000000000000000007ffffff62dfffffff600000000000000000
00000000000000000affffff905fffffffd10000000000000000
0000000000000000afffffffb4effffffffd1000000000000000
000000000000000affffffffaeffffffffffd100000000000000
00000000000000afffffa488efffff48fffffd10000000000000
0000000000000afffffa001efffff4008fffffd1000000000000
000000000000afffffa0005fffff400008fffffd100000000000
00000000000afffffa00002ffff40000008fffffd10000000000
00005dd600afffffa0000005cc4000000008fffffd1006720000
0001efff7afffffa000000000000000000008fffffd2cffe1000
0002ffffffffffa00000000000000000000008ffffffffff6000
0000cffffffffa0000000000000000000000008fffffffff4000
00002dffffffa000000000000000000000000008fffffff90000
00000affffff7000000000000000000000000001dfffffe10000
00001ffffffff60000000000000000000000001cfffffff70000
00001efffffffd0000000000000000000000006ffffffff70000
000006efadfffd0000000000000000000000007ffffcffd20000
0000001102cfe50000000000000000000000002eff9035100000
0000000000031000000000000000000000000001640000000000
0000000000000000000000000000000000000000000000000000
0000000000000000000000000000000000000000000000000000
0000000000000000000000000000000000000000000000000000
]],
[[
0000000000000000000000000000000000000000000000000000
0000000000000000000000000000000000000000000000000000
0000000000000000000000000000000000000000000000000000
0000000000000000000000000000000000000000000000000000
0000000000000000000000000000000000000000000000000000
0000000000000000000000000000000000000000000000000000
0000000000000000000000000000000000000000000000000000
0000000000000000000000000000000000000000000000000000
0000000000000000000000123443210000000000000000000000
00000000000000000037aeffffffffda73000000000000000000
00000000000000017dffffffffffffffffc61000000000000000
000000000000006effffffffffffffffffffe600000000000000
0000000000003cffffffffffffffffffffffffc3000000000000
000000000006fffffffffffecaacefffffffffff600000000000
00000000008fffffffffe8300000038efffffffff80000000000
000000000afffffffff81000000000018fffffffffa000000000
000000008ffffffffe4000000000000004effffffff900000000
00000007ffffffffe200000003300000002effffffff70000000
0000005fffffffff40000000076000000004fffffffff4000000
000001effffffff8000000000cb0000000008ffffffffe100000
00000affffffffe1000000003ff3000000001effffffffa00000
00006fffffffff8000000000bffb0000000008fffffffff50000
0001efffffffff3000000007ffff7000000003fffffffffe1000
0007fffffffffe000000007ffffff800000000efffffffff7000
001efffffffffc0000002affffffffa2000000cfffffffffe100
009ffffffffffa00025affffffffffffa52000affffffffff800
008ffffffffffa00025affffffffffffa52000bffffffffff800
001efffffffffc0000002affffffffa2000000cfffffffffe100
0007fffffffffe000000007ffffff700000000efffffffff6000
0000dfffffffff3000000007ffff7000000003fffffffffd0000
00004fffffffff8000000000bffb0000000008fffffffff40000
000008ffffffffe1000000003ff3000000001effffffff800000
000000cffffffff8000000000cb0000000008ffffffffc000000
0000003effffffff40000000076000000004ffffffffe3000000
00000004ffffffffe200000003300000002effffffff40000000
000000005ffffffffe4000000000000004effffffff600000000
0000000007fffffffff81000000000018fffffffff7000000000
00000000005fffffffffe8300000038effffffffe50000000000
000000000003effffffffffecaaceffffffffffe300000000000
00000000000019ffffffffffffffffffffffffa1000000000000
000000000000004dffffffffffffffffffffc400000000000000
00000000000000004affffffffffffffffb50000000000000000
00000000000000000026adffffffffda62000000000000000000
0000000000000000000000123443210000000000000000000000
0000000000000000000000000000000000000000000000000000
0000000000000000000000000000000000000000000000000000
0000000000000000000000000000000000000000000000000000
0000000000000000000000000000000000000000000000000000
0000000000000000000000000000000000000000000000000000
0000000000000000000000000000000000000000000000000000
0000000000000000000000000000000000000000000000000000
0000000000000000000000000000000000000000000000000000
]],
[[
0000000000000000000000000000000000000000000000000000
0000000000000000000000000000000000000000000000000000
0000000000000000000000000000000000000000000000000000
0000000000000000000000000000000000000000000000000000
0000000000000000000000000000000000000000000000000000
0000000000000000000000135676530000000000000000000000
000000000000000000028cffffffffeb82000000000000000000
000000000000000004bfffffffffffffffa40000000000000000
0000000000000002bfffffffffffffffffffa100000000000000
000000000000005efffffffffffffffffffffe60000000000000
00000000000008fffffffffffffffffffffffff9000000000000
0000000000008fffffffffffffffffffffffffff900000000000
000000000006fffffffffffffffffffffffffffff968abb82000
00000000004fffffffffffffffffffffffffffffffffffffe400
0000000001dffffffffffffffffffffffffffffffffffffffc00
0000000008ffffffffffffffffffffffffffffffffffdbefff00
000000002fffffffffffffffffffffffffffffffffff31effd00
000000009fffffffffffffffffffffffffffffffffff9afff800
00000001effffffffffffffffffffffffffffffffffe9fffd100
00000005ffffffffffffffffffffffffffffffffffc7ffff3000
00000009fffffffffffffffffffffffffffffffffa6ffff60000
0000000cfffffffffffffffffffffffffffffffe66ffff800000
0000000fffffffffffffffffffffffffffffffb28ffff9000000
0000001fffffffffffffffffffffffffffffe71bffff81000000
0000003ffffffffffffffffffffffffffffa24effff859000000
0000003ffffffffffffffffffffffffffd41affffe59f8000000
0000001ffffffffffffffffffffffffd606effffc5cff7000000
0000003ffffffffffffffffffffffe715cfffff97ffff3000000
000003effffffffffffffffffffd716dfffffc6cfffff0000000
00002efffffffffffffffffffb516dfffffe79ffffffb0000000
0001dfffefffffffffffffe834afffffff97efffffff50000000
000bfffc7ffffffffffea437dffffffe86dffffffffe00000000
006fffd12fffffffd9548dfffffffe86dffffffffff700000000
01efff300cffeb7459effffffffb67dfffffffffffd000000000
06fff700057569dfffffffffd748efffffffffffff4000000000
09fff6568bdffffffffffc835bfffffffffffffff80000000000
08ffffffffffffffffb625aeffffffffffffffffb00000000000
02effffffffffeb7426aeffffffffffffffffffb000000000000
003cfffffca73148cfffffffffffffffffffffa1000000000000
00001222000001affffffffffffffffffffff700000000000000
0000000000000006effffffffffffffffffb2000000000000000
000000000000000017dffffffffffffffa400000000000000000
000000000000000000038ceffffffea610000000000000000000
0000000000000000000000023442100000000000000000000000
0000000000000000000000000000000000000000000000000000
0000000000000000000000000000000000000000000000000000
0000000000000000000000000000000000000000000000000000
0000000000000000000000000000000000000000000000000000
0000000000000000000000000000000000000000000000000000
0000000000000000000000000000000000000000000000000000
0000000000000000000000000000000000000000000000000000
0000000000000000000000000000000000000000000000000000
]],
[[
0000000000000000000000000000000000000000000000000000
0000000000000000000000000000000000000310000000000000
0000000000000000000000000000000000000640000000000000
0000000000000000000000000000000000000a70000000000000
0000000000000000000000000000000000000ec0000000000000
000000006accccccca6100000000000000005ff3000000000000
0000002dfffffffffffd3000000000000000cffa000000000000
000002efffffffffffffe200000000000006ffff300000000000
000009fffffffffffffffb0000000000003effffd10000000000
00001effffffffffffffff100000000002dffffffc1000000000
00003fffffffffffffffff40000000004effffffffd200000000
00004fffffffffffffffff5000000029ffffffffffff81000000
00004fffffffffffffffff5000015afffffffffffffffe941000
00004fffffffffffffffff500027bfffffffffffffffffea7100
00004fffffffffffffffff500000028effffffffffffd6100000
00004fffffffffffffffff5000000001affffffffff810000000
00004fffffffffffffffff500000000007ffffffff5000000000
00003fffffffffffffffff4000000000007ffffff50000000000
00000effffffffffffffff1000000000000affff800000000000
000009fffffffffffffffa00000000000001effd000000000000
000001dfffffffffffffe2000000000000008ff5000000000000
0000002cfffffffffffd30000000000000002fe0000000000000
0000000059bbbbbbb95000000000000000000c90000000000000
0000000000000000000000000000000000000850000000000000
0000000000000000000000000000000000000420000000000000
0000000000000000000000000000000000000100000000000000
0000000000000000000000000000000000000000000000000000
0000000000000000000000000000000000000000000000000000
0000000000000000000000000000000000000000000000000000
0000000169aaaaaaa9620000000000017cfffffffeb400000000
0000003aaaaaaaaaaaaa40000000002dffffffffffff90000000
000002aaaaaaaaaaaaaaa300000001dffffffffffffff8000000
000008aaaaaaaaaaaaaaa800000007ffffffffffffffff100000
00001aaaaaaaaaaaaaaaaa1000000cffffffffffffffff600000
00002aaaaaaaaaaaaaaaaa3000000effffffffffffffff800000
00002aaaaaaaaaaaaaaaaa3000000effffffffffffffff900000
00002aaaaaaaaaaaaaaaaa3000000effffffffffffffff900000
00002aaaaaaaaaaaaaaaaa3000000effffffffffffffff900000
00002aaaaaaaaaaaaaaaaa3000000effffffffffffffff900000
00002aaaaaaaaaaaaaaaaa3000000effffffffffffffff900000
00002aaaaaaaaaaaaaaaaa3000000effffffffffffffff900000
00002aaaaaaaaaaaaaaaaa2000000dffffffffffffffff700000
000009aaaaaaaaaaaaaaaa0000000affffffffffffffff400000
000005aaaaaaaaaaaaaaa600000003fffffffffffffffc000000
0000008aaaaaaaaaaaaa80000000008fffffffffffffe3000000
00000006aaaaaaaaaaa7100000000006effffffffffc30000000
0000000014566666542000000000000015888888874000000000
0000000000000000000000000000000000000000000000000000
0000000000000000000000000000000000000000000000000000
0000000000000000000000000000000000000000000000000000
0000000000000000000000000000000000000000000000000000
0000000000000000000000000000000000000000000000000000
]],
[[
00000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000
00000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000
00000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000
00000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000
00000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000
0000000000000000000000000000000000000000000000489abccba9840000000000000000000000000000000000000000000000
0000000000000000000000000000000000000000000007ffffffffffff9000000000000000000000000000000000000000000000
00000000000000000000000000000000000000000000bffffffffffffffc10000000000000000000000000000000000000000000
00000000000000000000000000000000000000000001ffffffffffffffff40000000000000000000000000000000000000000000
00000000000000000000000000000000000000000005ffffffffffffffff80000000000000000000000000000000000000000000
00000000000000000000000000000000000000000008ffffffffffffffffb0000000000000000000000000000000000000000000
0000000000000000000000000000000000000000000bffffffffffffffffe0000000000000000000000000000000000000000000
0000000000000000000000000000000000000000000efffffffffffffffff2000000000000000000000000000000000000000000
0000000000000000000000000000000000000000003ffffffffffffffffff6000000000000000000000000000000000000000000
0000000000000000000000000010000000000000008ffffffffffffffffffa000000000000000000000000000000000000000000
00000000000000000000004acfe600000000000007ffffffffffffffffffff700000000000002beca40000000000000000000000
0000000000000000000006ffffffb200000000007ffffffffffffffffffffff6000000000008ffffff6000000000000000000000
000000000000000000008ffffffffe700000016cffffffffffffffffffffffffd710000003dffffffff900000000000000000000
0000000000000000000afffffffffffc54239effffffffffffffffffffffffffffe943339fffffffffffa0000000000000000000
0000000000000000009ffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffa000000000000000000
000000000000000008ffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffff800000000000000000
00000000000000006ffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffff60000000000000000
0000000000000004ffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffff4000000000000000
000000000000000affffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffa000000000000000
000000000000000cffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffc000000000000000
000000000000000efffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffff000000000000000
000000000000000bffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffe100000000000000
0000000000000002ffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffff6000000000000000
00000000000000008ffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffb0000000000000000
00000000000000000dffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffe20000000000000000
000000000000000003ffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffff700000000000000000
0000000000000000009ffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffc000000000000000000
0000000000000000004ffffffffffffffffffffffffffffffffeeffffffffffffffffffffffffffffffff5000000000000000000
0000000000000000003fffffffffffffffffffffffffffb7420000247bfffffffffffffffffffffffffff4000000000000000000
0000000000000000003ffffffffffffffffffffffffe7200000000000027effffffffffffffffffffffff2000000000000000000
0000000000000000004ffffffffffffffffffffffe71000000000000000017effffffffffffffffffffff3000000000000000000
0000000000000000009fffffffffffffffffffffc2000000000000000000002cfffffffffffffffffffff9000000000000000000
000000000000000001effffffffffffffffffff90000000000000000000000009ffffffffffffffffffffe100000000000000000
000000000000000006ffffffffffffffffffff8000000000000000000000000008ffffffffffffffffffff600000000000000000
00000000000000000dfffffffffffffffffff900000000000000000000000000009fffffffffffffffffffc00000000000000000
00000000000000006fffffffffffffffffffc000000000000000000000000000000cfffffffffffffffffff70000000000000000
0000000000000007fffffffffffffffffffe20000000000000000000000000000002efffffffffffffffffff7000000000000000
00000000000026affffffffffffffffffff7000000000000000000000000000000007ffffffffffffffffffff830000000000000
0000000148beffffffffffffffffffffffe1000000000000000000000000000000001efffffffffffffffffffffeb85100000000
0000000cffffffffffffffffffffffffff700000000000000000000000000000000007ffffffffffffffffffffffffffb0000000
0000008fffffffffffffffffffffffffff200000000000000000000000000000000002fffffffffffffffffffffffffff7000000
000004fffffffffffffffffffffffffffb000000000000000000000000000000000000bfffffffffffffffffffffffffff400000
000008fffffffffffffffffffffffffff70000000000000000000000000000000000007fffffffffffffffffffffffffff800000
000009fffffffffffffffffffffffffff40000000000000000000000000000000000004fffffffffffffffffffffffffff900000
00000afffffffffffffffffffffffffff20000000000000000000000000000000000002fffffffffffffffffffffffffffa00000
00000bfffffffffffffffffffffffffff00000000000000000000000000000000000000fffffffffffffffffffffffffffb00000
00000cffffffffffffffffffffffffffe00000000000000000000000000000000000000effffffffffffffffffffffffffc00000
00000cffffffffffffffffffffffffffe00000000000000000000000000000000000000effffffffffffffffffffffffffc00000
00000bfffffffffffffffffffffffffff00000000000000000000000000000000000000fffffffffffffffffffffffffffb00000
00000afffffffffffffffffffffffffff20000000000000000000000000000000000002fffffffffffffffffffffffffffa00000
000009fffffffffffffffffffffffffff40000000000000000000000000000000000004fffffffffffffffffffffffffff900000
000008fffffffffffffffffffffffffff70000000000000000000000000000000000007fffffffffffffffffffffffffff800000
000004fffffffffffffffffffffffffffb000000000000000000000000000000000000bfffffffffffffffffffffffffff400000
0000007fffffffffffffffffffffffffff200000000000000000000000000000000002fffffffffffffffffffffffffff8000000
0000000bffffffffffffffffffffffffff700000000000000000000000000000000007ffffffffffffffffffffffffffc0000000
00000000158befffffffffffffffffffffe1000000000000000000000000000000001effffffffffffffffffffffeb8410000000
000000000000038ffffffffffffffffffff7000000000000000000000000000000007ffffffffffffffffffffa62000000000000
0000000000000007fffffffffffffffffffe20000000000000000000000000000002ffffffffffffffffffff7000000000000000
00000000000000007fffffffffffffffffffc000000000000000000000000000000cfffffffffffffffffff60000000000000000
00000000000000000cfffffffffffffffffff90000000000000000000000000000afffffffffffffffffffd00000000000000000
000000000000000006ffffffffffffffffffff8000000000000000000000000008ffffffffffffffffffff600000000000000000
000000000000000001effffffffffffffffffff9000000000000000000000000affffffffffffffffffffe100000000000000000
0000000000000000009fffffffffffffffffffffc2000000000000000000002cfffffffffffffffffffff9000000000000000000
0000000000000000003ffffffffffffffffffffffe71000000000000000017fffffffffffffffffffffff4000000000000000000
0000000000000000002ffffffffffffffffffffffffe7200000000000027effffffffffffffffffffffff3000000000000000000
0000000000000000004fffffffffffffffffffffffffffb7420000247bfffffffffffffffffffffffffff3000000000000000000
0000000000000000005ffffffffffffffffffffffffffffffffeeffffffffffffffffffffffffffffffff4000000000000000000
000000000000000000cffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffff9000000000000000000
000000000000000007ffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffff400000000000000000
00000000000000002effffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffd00000000000000000
0000000000000000bffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffff80000000000000000
0000000000000006ffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffff2000000000000000
000000000000001effffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffb000000000000000
000000000000000fffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffe000000000000000
000000000000000cffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffc000000000000000
000000000000000affffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffa000000000000000
0000000000000004ffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffff4000000000000000
00000000000000006ffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffff60000000000000000
000000000000000008ffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffff800000000000000000
0000000000000000009ffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffa000000000000000000
0000000000000000000afffffffffff933349effffffffffffffffffffffffffffe93245cfffffffffffa0000000000000000000
000000000000000000008ffffffffd400000016cffffffffffffffffffffffffd710000006effffffff900000000000000000000
0000000000000000000006ffffff8000000000006ffffffffffffffffffffff700000000002bffffff6000000000000000000000
00000000000000000000004aceb200000000000007ffffffffffffffffffff700000000000006efca40000000000000000000000
000000000000000000000000000000000000000000affffffffffffffffff8000000000000000100000000000000000000000000
0000000000000000000000000000000000000000006ffffffffffffffffff3000000000000000000000000000000000000000000
0000000000000000000000000000000000000000002fffffffffffffffffe0000000000000000000000000000000000000000000
0000000000000000000000000000000000000000000effffffffffffffffb0000000000000000000000000000000000000000000
0000000000000000000000000000000000000000000bffffffffffffffff80000000000000000000000000000000000000000000
00000000000000000000000000000000000000000008ffffffffffffffff50000000000000000000000000000000000000000000
00000000000000000000000000000000000000000004ffffffffffffffff20000000000000000000000000000000000000000000
00000000000000000000000000000000000000000001cffffffffffffffb00000000000000000000000000000000000000000000
0000000000000000000000000000000000000000000008ffffffffffff8000000000000000000000000000000000000000000000
0000000000000000000000000000000000000000000000489abccba9840000000000000000000000000000000000000000000000
00000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000
00000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000
00000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000
00000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000
00000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000
]],
[[
0000000000000000000000000000000000000000000000000000
0000000000000000000000003aa3000000000000000000000000
000000000000000000000001effe100000000000000000000000
000000000000000000000003ffff300000000000000000000000
000000000000000000000003ffff300000000000000000000000
000000000000000000000003ffff300000000000000000000000
000000000000000000000003ffff300000000000000000000000
000000000110000000000003ffff300000000000011000000000
000000007ff9000000000003ffff3000000000009ff700000000
00000001ffff900000000001effe100000000009ffff10000000
00000001fffff900000000004cc400000000009fffff10000000
000000009fffff900000000000000000000009fffff900000000
0000000009fffff8000000000000000000008fffff9000000000
00000000009ffffe00000000000000000000effff90000000000
000000000009fffc00000000022000000000cfff900000000000
0000000000008ec30000038dffffd83000003ce8000000000000
00000000000000000002affffffffffa20000000000000000000
0000000000000000003effffffffffffe4000000000000000000
000000000000000004ffffffffffffffff400000000000000000
00000000000000002effffffffffffffffe20000000000000000
0000000000000000affffffffffffffffffa0000000000000000
0000000000000003ffffffffffffffffffff3000000000000000
0000000000000008ffffffffffffffffffff8000000000000000
001333333100000dffffffffffffffffffffd000001333333100
03effffffe40000ffffffffffffffffffffff00004effffffe30
0affffffffc0002ffffffffffffffffffffff2000cffffffffa0
0affffffffc0002ffffffffffffffffffffff2000cffffffffa0
03effffffe40000ffffffffffffffffffffff00004effffffe30
001333333100000dffffffffffffffffffffd000001333333100
0000000000000008ffffffffffffffffffff8000000000000000
0000000000000003ffffffffffffffffffff3000000000000000
0000000000000000affffffffffffffffffa0000000000000000
00000000000000002effffffffffffffffe20000000000000000
000000000000000004ffffffffffffffff400000000000000000
0000000000000000003effffffffffffe4000000000000000000
00000000000000000002affffffffffa20000000000000000000
0000000000008ec30000038dffffd83000003ce8000000000000
000000000009fffc00000000022000000000cfff900000000000
00000000009ffffe00000000000000000000effff90000000000
0000000009fffff8000000000000000000008fffff9000000000
000000009fffff900000000000000000000009fffff900000000
00000001fffff900000000004cc400000000009fffff10000000
00000001ffff900000000001effe100000000009ffff10000000
000000007ff9000000000003ffff3000000000009ff700000000
000000000110000000000003ffff300000000000011000000000
000000000000000000000003ffff300000000000000000000000
000000000000000000000003ffff300000000000000000000000
000000000000000000000003ffff300000000000000000000000
000000000000000000000003ffff300000000000000000000000
000000000000000000000001effe100000000000000000000000
0000000000000000000000003aa3000000000000000000000000
0000000000000000000000000000000000000000000000000000
]],
[[
0000000000000000000000000000000000000000000000000000
0000000000000000000000000000000000000000000000000000
0000000000000000000000000000000000000000000000000000
0000000000000000000012000000000000000000000000000000
0000000000000000016bf3000000000000000000000000000000
00000000000000029effa0000000000000001200000000000000
000000000000008effff20000000000000004500000000000000
0000000000003cfffffa00000000000000008900000000000000
000000000005effffff50000000000000000de10000000000000
00000000006fffffffe00000000000000005ff70000000000000
0000000006ffffffffb0000000000000001dffe1000000000000
000000004fffffffff8000000000000000affffb000000000000
00000001efffffffff600000000000001affffffb10000000000
0000000bffffffffff40000000000005dffffffffe5000000000
0000005fffffffffff400000000048dffffffffffffd84100000
000000dfffffffffff400000000026bffffffffffffc62000000
000005ffffffffffff50000000000003cffffffffd4000000000
00000cffffffffffff7000000000000009ffffffa10000000000
00002fffffffffffff90000000000000009ffffa000000000000
00007fffffffffffffc0000000000000000cffd1000000000000
0000bffffffffffffff20000000000000004ff60000000000000
0000effffffffffffff70000000000000000de00000000000000
0002fffffffffffffffc00000000000000007900000000000000
0003ffffffffffffffff40000000000000004500000000000000
0005ffffffffffffffffc0000000000000001200000000000000
0005fffffffffffffffff6000000000000000000000000000000
0005fffffffffffffffffe200000000000000000000000000000
0004ffffffffffffffffffd10000000000000000000000000000
0003fffffffffffffffffffb1000000000000000000000000000
0000ffffffffffffffffffffc100000000000000000000000000
0000dffffffffffffffffffffd30000000000000000000000000
00009ffffffffffffffffffffff8000000000000000000000000
00005fffffffffffffffffffffffd61000000000000001690000
00000effffffffffffffffffffffffe94100000000159ef50000
000009ffffffffffffffffffffffffffffca9879acffffe00000
000002ffffffffffffffffffffffffffffffffffffffff700000
0000009ffffffffffffffffffffffffffffffffffffffe100000
0000001efffffffffffffffffffffffffffffffffffff6000000
00000006ffffffffffffffffffffffffffffffffffffb0000000
00000000affffffffffffffffffffffffffffffffffe20000000
000000001cfffffffffffffffffffffffffffffffff300000000
0000000001cfffffffffffffffffffffffffffffff4000000000
00000000001cffffffffffffffffffffffffffffe40000000000
000000000000affffffffffffffffffffffffffd300000000000
00000000000005efffffffffffffffffffffff91000000000000
0000000000000019ffffffffffffffffffffb300000000000000
000000000000000028efffffffffffffffa40000000000000000
000000000000000000048cefffffffda51000000000000000000
0000000000000000000000023444200000000000000000000000
0000000000000000000000000000000000000000000000000000
0000000000000000000000000000000000000000000000000000
0000000000000000000000000000000000000000000000000000
]],
[[
0000000000000000000000000000000000000000
0000000000000000000000000000000000000000
0000000000000000000000000000000000000000
0000000000000000000000000000000000000000
0000000000000000000000000000000000000000
008c70000000000000000000000000000006c900
03fffa10000000000000000000000000009fff50
03ffffc20000000000000000000000001bffff60
01fffffe400000000000000000000003dfffff40
01effffff6000000000000000000005effffff30
00cffeffff80000000000000000007ffffefff20
00bff97ffffa10000000000000009ffff86ffe10
00affa06ffffc20000000000001bffff707ffd00
008ffc003dfffe400000000003dfffe5009ffb00
007ffd0002cffff6000000005efffd3000affa00
005ffe10001affff80000007ffffb10000bff900
004fff2000008ffffa00009ffff9000000dff700
003fffb3000005efff4003ffff7000002afff600
001dfffe7000004fff5005fff5000006efffe200
0002bffffb30000eff5005ffe00002affffc3000
00000dffffe7101eff5005ffe1006effffe10000
000007ffffffa01eff5005ffe108ffffffa00000
000003ffffffd01eff5005ffe10cffffff500000
000000cffcbd501eff5005ffe104dcaffe100000
0000007ffd01001eff5005ffe10010bffa000000
0000003fff60001eff5005ffe10005fff5000000
0000000cfff9201eff5005ffe102afffe1000000
00000006ffffe71eff5005ffe28effff80000000
000000006dffffdeff5005ffeeffffd500000000
00000000018effffff5005ffffffe71000000000
000000000002afffff6005fffff9200000000000
00000000000004cfff6004fffb30000000000000
0000000000000006ca10009c6000000000000000
0000000000000000000000000000000000000000
0000000000000000000000000000000000000000
0000000000000000000000000000000000000000
0000000000000000000000000000000000000000
0000000000000000000000000000000000000000
0000000000000000000000000000000000000000
0000000000000000000000000000000000000000
]],
[[
0000000000000000000560000000000000000000
0000000000000000006ff8000000000000000000
000000000000000000affc000000000000000000
0000000000000000008ffb000000000000000000
0000000000000000008ffb000000000000000000
0000000000000000008ffb000000000000000000
00000000000000048beffeb84000000000000000
00000000000006cffffffffffd60000000000000
000000000002bffffffffffffffc300000000000
00000000004effffc8bffd8cfffff50000000000
0000000004ffffb4008ffb003affff5000000000
000000002efff700009ffb00006efff300000000
00000000bfff5000002bc3000003effd10000000
00000005fff700000000000000005fff70000000
0000000cffb000000000000000000affe1000000
0000004fff30000000000000000002fff5000000
0000008ffc00000000000000000000bffa000000
000000bff7000000000330000000006ffd000000
069888effb992000008ff90000019abfffaaaa70
5fffffffffffb00003ffff40000afffffffffff7
6fffffffffffc00003ffff40000bfffffffffff8
08bbbcfffdbb3000009ffb000002aabfffaaab91
000000bff7000000000440000000005ffd000000
0000009ffc00000000000000000000affa000000
0000004fff30000000000000000001eff6000000
0000000dffa0000000000000000009ffe1000000
00000006fff500000000000000004fff80000000
00000000cfff3000001aa2000002effd10000000
000000003fffe500009ffb00004efff400000000
0000000005ffff9200affa0029ffff7000000000
00000000005fffffb6bffb6aeffff70000000000
000000000003cffffffffffffffd400000000000
00000000000017dffffffffffe81000000000000
0000000000000015adffffda6100000000000000
000000000000000000affa000000000000000000
000000000000000000affa000000000000000000
000000000000000000affa000000000000000000
000000000000000000affb000000000000000000
0000000000000000007ff9000000000000000000
0000000000000000000781000000000000000000
]],
[[
0000000000000000000000000000000000000000
0000000000000000000000000000000000000000
0000000000000000000000000000000000000000
0000000000000000000000000000000000000000
0000000000000000000000000000000000000000
0000000000000000004dd5000000000000000000
000000000000000005ffff600000000000000000
00000000000000007ffffff80000000000000000
0000000000000008ffffffff9000000000000000
000000000000009fffffeffffa10000000000000
0000000000001bffffff35ffffb1000000000000
000000000001cffffff8005efffc200000000000
00000000002dffffffc00003efffd30000000000
0000000003efffefff3000002dfffe4000000000
000000004efffcbff800000002cffff500000000
00000005ffffb5efc0000000001bffff60000000
0000007ffffa0dff300000000000affff8000000
000008ffff909ff800000000000008ffff900000
00009ffff801ffd0000000000000007ffffa1000
001bffff70005a300000000000000006ffffb100
01cfffe60000000000000000000000005efffd20
06ffff8000000000000000000000000006ffef70
03fffffc741000000000000000000147beffff40
004cffffffeca86543333334568aceffffffd400
00006dfffffffffffffffffffffffffffffa1000
00000159dffffffffffffffffffffffdaef80000
0000000003dffedeeffffffeeddffe301ef90000
0000000000cffa0112333321108ffd002ef90000
00000000008ffd100000000000dff9002ef90000
00000000003fff400000000003fff4002ef90000
00000000000dffc0000000000bffe1002ef90000
000000000006fff9000000008fff70002ff90000
000000000000cfffb300002afffd10001ce40000
0000000000002effffb99befffe3000000100000
00000000000002cffffffffffd30000000000000
0000000000000008dffffffe8100000000000000
0000000000000000159bb9510000000000000000
0000000000000000000000000000000000000000
0000000000000000000000000000000000000000
0000000000000000000000000000000000000000
]],
[[
0000000000000000000000000000000000000000
0000000000000000000000000000000000000000
0000000000000000000000000000000000000000
0000000000000000123333210000000000000000
00000000001479cdeffffffedca7410000000000
000000015aeffffffffffffffffffea610000000
0000017dffffffffffffffffffffffffe8100000
00005dffffffeca8765555678aceffffffe50000
0006ffffea63100000000000000136aeffff7000
004fffe82000000000000000000000017efff500
00cffe3000000000000000000000000002dffd00
01eff801000000000000000000000000106fff20
00dffb0000000000000000000000000000affe10
008fffa20000000000000000000000002afff900
000bfffe951000000000000000000149efffc100
0001afffffeb8642210000112468befffffb1000
000006dfffffffffeeddddeefffffffffd600000
00000016bffffffffffffffffffffffb61000000
00000000026aceffffffffffffeda62000000000
0000002100000135679889875320000013000000
000009fd300000000004500000000002dfa00000
00002fff90000000006ff30000000008fff40000
00001effc000000006fff4100000000bfff20000
00000bffe20000005ffffdd70000001effc00000
000007fff70000008ffffffb0000006fff800000
000002fffd000000058ff861000000cfff300000
000000afff700000002ff300000006fffb000000
0000003fffe200000009a10000001efff4000000
00000009fffb0000000000000000afffa0000000
00000002efffb10000000000001affff20000000
000000005ffffc300000000002cffff600000000
0000000007fffff9300000039effff8000000000
00000000006efffffcb99bcffffff60000000000
000000000003cffffffffffffffd400000000000
00000000000017dffffffffffd71000000000000
00000000000000159ceffec95100000000000000
0000000000000000001221000000000000000000
0000000000000000000000000000000000000000
0000000000000000000000000000000000000000
0000000000000000000000000000000000000000
]],
[[
0000000000000000000000000000000000000000
0000000000000000000000000000000000000000
0000000000000000000000000000000000000000
0000000000000005aca600000000000000000000
00000000000002bfffffa0000000000000000000
0000000000001dfffffff9000000000000000000
0000000000007fefc8cfff300000000000000000
0000000000004ffa002eff900000003552000000
00000000000004600009ffc000004bfffe910000
00000000000000000006ffd00006fffffffc1000
0000000000000000000affc0004ffffeffff9000
0025444444444444559fff80004fff612bfff300
02effffffffffffffffffe100007b40001eff900
05ffffffffffffffffffe40000000000009ffd00
01bffffffffffffffec8200000000000005ffe10
00022222222222222100000000000000005ffe10
0000000000000000000000000000000000affd00
0000000000000000000000000000000007fff900
0000039999999999999999999999999adfffe200
00000dffffffffffffffffffffffffffffff4000
00001effffffffffffffffffffffffffffb30000
000004bbbbbbbbbbbbbbbbbbbbbbbbba73000000
0000000000000000000000000000000000000000
0000000000000000000000000000000000000000
0001000000000000000000100000000000000000
01aeddddddddddddddddddedb730000000000000
05fffffffffffffffffffffffff9000000000000
02efffffffffffffffffffffffffa00000000000
0036666666666666666666679efff60000000000
00000000000000000000000002cffc0000000000
000000000000000000000000006ffe1000000000
000000000000000000004300005ffe1000000000
00000000000000000008ff5000affd0000000000
0000000000000000000dfff738fff80000000000
00000000000000000005ffffffffe10000000000
000000000000000000006ffffffe400000000000
0000000000000000000004bffea2000000000000
0000000000000000000000023100000000000000
0000000000000000000000000000000000000000
0000000000000000000000000000000000000000
]],
[[
0000000000000000000000000000000000000000
0000000000000000000000000000000000000000
0000000000000000000000000000000000000000
0000000000017b500000000004b8200000000000
00000000018efff2000000001effe82000000000
000000017efffff4000000003fffffe820000000
0000017efffffff8000000006fffffffe8200000
00018efffffcdffe20000001dffecfffffe82000
006efffffc606fffd200002cfff705cfffffe700
03fffffc60000cfffea77aefffd10005cfffff40
05fffd60000001dffffffffffd20000005cfff60
02fff8000000001bffffffffb2000000006fff30
00dffb00000000004adeeda40000000000affe10
00bffd0000000000000220000000000000cffc00
008fff2000100000000000000000010001eff900
005fff5159dc2000000000000001cda624fff600
002fffdeffff9000000220000008ffffedfff300
000dffffffffa000003ef4000009ffffffffe100
000bffffffffa000008ff9000009ffffffffc000
0003deb73cffa000006ff7000009ffd37bee4000
000011000cffa004cbdffdbc5009ffd000110000
000000000cffa00dffffffffe009ffd000000000
000000000cffa008ffffffff9009ffd000000000
000000000cffa000438ff9340009ffd000000000
000000000cffa000007ff8000009ffd000000000
000000000cffa000006ff7000009ffd000000000
000000000cffa000000770000009ffd000000000
000000000cffa000000000000009ffd000000000
000000000cffa000000000000009ffd000000000
000000000cffa000000000000009ffd000000000
000000000cffa000000000000009ffd000000000
000000000cffa000000000000009ffd000000000
000000000cffa000000000000008ffd000000000
000000000cffdaaaaaaaaaaaaaadffd000000000
000000000cffffffffffffffffffffd000000000
000000000bffffffffffffffffffffc000000000
0000000002accccccccccccccccccb3000000000
0000000000000000000000000000000000000000
0000000000000000000000000000000000000000
0000000000000000000000000000000000000000
]],
[[
0000000000000000000000000000000000000000
0000000000000000000671000000000000000000
0000000000000000007ff9000000000000000000
000000000000000000affb000000000000000000
000000000000000000affa000000000000000000
000000000000000000affa000000000000000000
0000000000000008c29ff91c9000000000000000
000000000000001ffdcffccff200000000000000
0000000000000005ffffffff7000000000000000
0000020001a900005ffffff700008a1000200000
0001bfa205ff400005efff700003ff7018fc2000
0005fffe73ef700000affb000007fe25dfff7000
0002effffdefb00000affa00000bfdbffffe3000
000028efffffe10000affa00001effffffa30000
00000028effffa2000affa00008fffffb3000000
00000026dfffffe710affa005dfffffd62000000
000001efffffffffd5affa3bffffffffff200000
000001dfc9428efffffffefffffa359dfe200000
00000013000002affffffffffc40000032000000
0000000000000003cffffffd6000000000000000
0000000000000003cffffffc3000000000000000
00000002000002affffffffff920000011000000
000001ceb8428effffefffffffe7136aed200000
000002ffffffffffd48ffc6dffffefffff300000
00000037dfffffe7108ffb018efffffd84000000
00000018effffb20008ffb0002affffe81000000
000017effffff300008ffb00000efffffe710000
0001dffffddfd000008ffb00000afeeffffd2000
0005fffe82df9000009ffc000006fe58ffef7000
0001cfb205ff500004efff500003ff603bfd2000
0000130001ba10004ffffff500009c2000310000
0000000000000004efffffff5000000000000000
000000000000001efecffddff200000000000000
0000000000000009d37ffb3db100000000000000
0000000000000000109ffc010000000000000000
0000000000000000008ffb000000000000000000
0000000000000000009ffc000000000000000000
0000000000000000008ffa000000000000000000
0000000000000000001891000000000000000000
0000000000000000000000000000000000000000
]],
[[
0000000000000000000000000000000000000000
0000000000000000000000000000000000000000
0000000000000000000000000000000000000000
0000000000000000000000000000000000000000
0000000000000000000000000000000000000000
0000000000000000000000000000000000000000
0000000000000000134554310000000000000000
000000000000016adffffffeb620000000000000
0000000000018effffffffffffe9200000000000
00000000005dffffffffffffffffe60000000000
0000000008ffffffda8778adffffff9000000000
00000000afffffa4100000004afffffb00000000
00000009ffffc40000000000003bffffa0000000
0000006ffffa1000000000000000affff8000000
000002ffffa00000000000000005dfffff300000
00000afffb00000000000000003fffffffc00000
00003fffe20000000000000001dfff7dfff40000
00009fff80000000000000000bfff806fffa0000
0001dffe20000000000000008fffa001effe1000
0003fffa0000000000000005fffd10009fff5000
0006fff6000000000000003fffe300005fff8000
0008fff400000000000001dfff5000003fffa000
000afff20000000000000bfff80000001effb000
000afff2000000000049bfffa00000001effc000
000afff30000000007fffffc100000001effb000
0008fff4000000002ffffff5000000003fffa000
0006fff7000000005ffffff7000000006fff7000
0003fffb000000004ffffff500000000afff4000
0000cfff200000000bffffd100000001fffe1000
00008fb41000000001aefb20000000004af90000
0000230000000000000220000000000000320000
0000000000000000000000000000000000000000
0000000000000000000000000000000000000000
0000000000000000000000000000000000000000
0000000000000000000000000000000000000000
0000000000000000000000000000000000000000
0000000000000000000000000000000000000000
0000000000000000000000000000000000000000
0000000000000000000000000000000000000000
0000000000000000000000000000000000000000
]],
[[
0000000000000000000000000000000000000000
0000000000000000000000000000000000000000
0000000000000222222222222000000000000000
000000000001bffffffffffffb10000000000000
000000000004ffffffffffffffc1000000000000
000000000005fffffffffffffffc100000000000
000000000005ffe444444444cfffc10000000000
000000000005ffe0000000001cfffc1000000000
000000000005ffe10000000001cfffc100000000
000000000005ffe000000000001cfffc10000000
000000000005ffe6788741000001cfffc1000000
000000000004fffffffffea400001cfffc100000
00000000004cffffffffffffa20001cfffc10000
0000000007fffffebaaceffffe40001cfffc1000
000000008ffffa41000026cffff40001cfffc100
00000006fffd40005ec20007fffe20001cfef500
0000002fffd20000dff800005fffb00001cfd200
000000affe200000cff8000007fff50000152000
000003fff7010000bff8000000bffc0000000000
000008ffd1000000bff80000004fff3000000000
00000bff80565555dffb5555620dff7000000000
00001eff44fffffffffffffffe19ff9000000000
00002fff18ffffffffffffffff26ffb000000000
00002fff22ceeeeeffffeeeee907ffc000000000
00002fff30011111cff911111008ffb000000000
00000dff50000000bff80000000aff9000000000
00000bff90000000cff80000001eff6000000000
000007ffe1000000bff80000005fff2000000000
000002eff9000000cff9000000dffb0000000000
0000009fff500000bff6000009fff40000000000
0000001dfff40000297000008fff900000000000
00000004ffff71000000002afffc100000000000
000000005ffffd73101149efffd2000000000000
0000000004efffffeddefffffb20000000000000
00000000002afffffffffffe7000000000000000
00000000000039dfffffec710000000000000000
0000000000000002455310000000000000000000
0000000000000000000000000000000000000000
0000000000000000000000000000000000000000
0000000000000000000000000000000000000000
]],
[[
0000000000000000000000000000000000000000
0000000000000000000000000000000000000000
0000000000230000000000000031000000000000
0000000003ef70000000000009fd200000000000
000000388cffe888888888889fffb88884000000
000007ffffffffffffffffffffffffffff800000
00003ffffffffffffffffffffffffffffff40000
00008ffebdffecbcbbbbbbcbcfffdbcbeff90000
00008ffc06ffd000000000001eff5000affa0000
00008ffc07ffd000000000001eff5010affa0000
00008ffc07ffd000000000001eff5000affa0000
00008ffc07ffd000000000001eff5000affa0000
00008ffc07ffd000000000001eff5000affa0000
00008ffc07ffd111111111112eff5000affa0000
00008ffc07fffeeeeeeeeeeeefff5000affa0000
00008ffc07ffffffffffffffffff5000affa0000
00008ffc03effffffffffffffffd2000affa0000
00008ffb002555555555555555510000affa0000
00008ffb000000000000000000000000affa0000
00008ffb000000000000000000000000affa0000
00008ffb000000000000000000000000affa0000
00008ffb000000000000000000000000affa0000
00008ffb000002222222222222200000affa0000
00008ffb0001bffffffffffffffc1000affa0000
00008ffb0004ffffffffffffffff6000affa0000
00008ffb0005ffffffffffffffff7000affa0000
00008ffb0005ffe4444444444dff7000affa0000
00008ffb0005ffe0000000000dff7000affa0000
00008ffb0005ffe1000000000dff7000affa0000
00008ffb0005ffe1000000000dff7000affa0000
00008ffc0005ffe1000000000dff7010affa0000
00008ffb0004ffe0000000000dff6000affa0000
00008ffeaaacfffaaaaaaaaaaeffcaaadffa0000
00004ffffffffffffffffffffffffffffff50000
000008ffffffffffffffffffffffffffff900000
00000059aaacfffbaaaaaaaaafffcaaa95000000
000000000001efb0000000000afe200000000000
0000000000002510000000000052000000000000
0000000000000000000000000000000000000000
0000000000000000000000000000000000000000
]],
[[
0000000000000000000000000000000000000000
0000000000000000000000000000000000000000
0000000000000000000000000000000000000000
0018b300000000000000000000000000003a9100
007ffd0000000000000000000000000000cff800
00bffe1000000000000000000000000000dffd00
01efff2000000000000000000000000001dfff30
03ffff4000000000000000000000000002ffff50
06ffff7000000000000000000000000005ffff90
0affffc00000000000000000000000000affffc0
0bfffff40000000000000000000000003fffffd1
0dfffffc000000000000000000000000cfffffe2
0dffffff900000000000000000000008ffffffe2
1eff9dfff8000000000000000000007fffd7fff3
1eff63ffff90000000000000000008ffff34fff3
1eff806ffffb2000000000000001affff706fff3
0dffa006ffffe50000000000004dffff8007ffe2
0bffb03bffffff800000000007ffffffd409ffd1
0affc5effbbffffb20000001bffffcafff6bffc0
08ffffff9008ffffd200001cffff9008ffffff90
04fffff700005efffd2001cfffe600005fffff50
01dffe40000002cfff7006fffd30000003cfff20
009fff300000004fff5003fff700000001effb00
003fffb00000009ffd0000bffb00000008fff500
000afff5000001dff900006fff2000003fffc000
0002fffe200004fff400002fff600000cfff4000
00008fffc10009ffd000000bffb0000afffa0000
00000bfffb101dff92566526fff201afffd10000
000002efffc34fffeffffffdfff63cfffe300000
0000003efffecffffffffffffffdefffe4000000
00000003dfffffffffeddefffffffffc30000000
0000000019ffffff94200148efffff9100000000
00000000004bffd3000000002dffb40000000000
0000000000004720000000000174000000000000
0000000000000000000000000000000000000000
0000000000000000000000000000000000000000
0000000000000000000000000000000000000000
0000000000000000000000000000000000000000
0000000000000000000000000000000000000000
0000000000000000000000000000000000000000
]],
[[
0000000000000000000000000000000000000000
0000000000000000000000000000000000000000
0000000000000000000000000000000000000000
0000000000000000000000000000000000000000
0000000000000000000000000000000000000000
0000026777777777777777777777777776300000
00007ffffffffffffffffffffffffffffff80000
0004ffffffffffffffffffffffffffffffff5000
0009ffeddddddddddddddddddddddddddeffb000
000affa000000000000000000000000009ffc000
000affa000000000000000000000000008ffb000
000affa000343444444444444444430008ffb000
000affa004ffffffffffffffffffff6008ffb000
000affa009ffffffffffffffffffffa008ffb000
000affa003dffffffffffffffffffe4008ffb000
000affa000122222222222222222210008ffb000
000affa000000000000000000000000008ffb000
000affa000000000000000000000000008ffb000
000affa000798888897000000000000008ffb000
000affa007fffffffff700000000000008ffb000
000affa007fffffffff700000000000008ffb000
000affa0019bbbbbbb9100000000000008ffb000
000affa000000000000000000000000008ffb000
000affa000000000000000000000000008ffb000
000affa000000000000000000000000008ffb000
000affc55555555555555555555555555bffc000
0007ffffffffffffffffffffffffffffffff9000
0001dffffffffffffffffffffffffffffffe2000
00002aeeeeeeeeeeeeeeeeeeeeeeeeeeeeb30000
0000001111111111111111111111111111000000
0000000000000000000000000000000000000000
0000000000000000000000000000000000000000
0000000000000000000000000000000000000000
0000000000000211111111111120000000000000
000000000001bfeeeeeeeeeeeefc200000000000
000000000005ffffffffffffffff700000000000
000000000002effffffffffffffe300000000000
0000000000002555555555555552000000000000
0000000000000000000000000000000000000000
0000000000000000000000000000000000000000
]]
}
local function nativeIcon(ic,id)
    if not (Content and Content.fromObject and buffer and buffer.fromstring) then return false end
    local tex,img
    local ok=pcall(function()
        local mask=hd[ic.asset or id] or masks[ic.asset or id]
        local width=#mask:match("[0-9a-f]+")
        local size=Vector2.new(width,width)
        tex=game:GetService("AssetService"):CreateEditableImage({Size=size})
        if not tex then error("No image memory") end
        local rgba={}
        for i=0,15 do rgba[("0123456789abcdef"):sub(i+1,i+1)]=string.char(255,255,255,i*17) end
        local pixels=mask:gsub("%s",""):gsub(".",rgba)
        assert(#pixels==width*width*4,"Invalid icon dimensions")
        tex:WritePixelsBuffer(Vector2.new(0,0),size,buffer.fromstring(pixels))
        img=Instance.new("ImageLabel")
        img.Name="Ink"
        img.ImageTransparency=1
        img.ImageColor3=ic.color
        img.BackgroundTransparency=1
        img.BorderSizePixel=0
        img.Size=ud(1,0,1,0)
        img.ZIndex=7
        img.Active=false
        img.Selectable=false
        img.ImageContent=Content.fromObject(tex)
        img.Parent=ic.host
    end)
    if not ok then
        if img then pcall(function() img:Destroy() end) end
        if tex then pcall(function() tex:Destroy() end) end
        return false
    end
    bind(group(ic.fade or (id>1 and id<=6 and FX.dockAlpha or scene),1),img,"ImageTransparency")
    ic.image,ic.texture=img,tex
    return true
end
-- 22 px Frost mark. Spans are cut at every transparent gap, including the hollow centre.
-- Visual ideas adapted from the supplied cashdice.lua: layered strokes, alignment guides and trail styling.
function FX.drawBadge(ic)
    local pixels=[[
0000000000330000000000
0000000000440000000000
0000000220440220000000
0000020243443420200000
0000141024444201410000
0132042002442002402310
0144343000440003434410
0013444000440004443100
0012444423443244442100
0144322444224442234410
0010000042002400000100
0010000042002400000100
0144322444224442234410
0012444423443244442100
0013444000440004443100
0144343000440003434410
0132042002442002402310
0000141024444201410000
0000020243443420200000
0000000220440220000000
0000000000440000000000
0000000000330000000000
]]
    local y=0
    local g=group(scene,1)
    for row in pixels:gmatch("[0-4]+") do
        local x=1
        while x<=#row do
            local level=row:sub(x,x)
            local stop=x+1
            while stop<=#row and row:sub(stop,stop)==level do stop=stop+1 end
            if level~="0" then
                local strip=box(ic.host,"Facet",xy(x-1,y),xy(stop-x,1),7,ic.color,0,g,tonumber(level)*.25)
                ic.parts[#ic.parts+1]=strip
            end
            x=stop
        end
        y=y+1
    end
end
-- Native-size mask keeps the Settings cog sharp with no image support.
masks[6]=[[
0000004ff4000000
0003006ff6003000
00bf77dffd77fb00
03ffffffffffff30
007ffffffffff700
007fff7117fff700
46dff700007ffd64
fffff100001fffff
fffff100001fffff
46dff700007ffd64
007fff7117fff700
007ffffffffff700
03ffffffffffff30
00bf77dffd77fb00
0003006ff6003000
0000004ff4000000
]]
local function drawMask(id)
    local ic=icons[id]
    if id==1 then FX.drawBadge(ic) return true end
    local host,c=ic.host,ic.color
    if ic.asset then
        if nativeIcon(ic,id) then return true end
        -- One run per contiguous group of ink, never span a transparent pixel.
        -- Relative edges scale with the host without an additional UIScale.
        local g=group(ic.fade or scene,1)
        local y,prev=0,{}
        for line in masks[ic.asset]:gmatch("[0-9a-f]+") do
            local row=line:gsub("[0123]"," "):gsub("[456789]","a"):gsub("[bcdef]","f")
            local x,nextRow=1,{}
            while x<=#row do
                local ch=row:sub(x,x)
                local stop=x+1
                while stop<=#row and row:sub(stop,stop)==ch do stop=stop+1 end
                if ch~=" " then
                    local key=(x*20+stop)*2+(ch=="a" and 1 or 0)
                    local run=prev[key]
                    if run then
                        run[1].Size=ud((stop-x)/18,0,(y+1-run[2])/18,0)
                    else
                        local part=box(host,"Stroke",ud((x-1)/18,0,y/18,0),ud((stop-x)/18,0,1/18,0),7,c,0,g,ch=="a" and .48 or 1)
                        ic.parts[#ic.parts+1]=part
                        run={part,y}
                    end
                    nextRow[key]=run
                end
                x=stop
            end
            prev=nextRow
            y=y+1
        end
        return true
    end
    if not ic.lines then
        if nativeIcon(ic,id) then return true end
        ic.lines=masks[ic.asset or id]:gmatch("[0-9a-f]+")
        ic.group=group(ic.fade or (id>1 and id<=6 and FX.dockAlpha or scene),0)
        ic.y=0
    end
    local g=ic.group
    local y=ic.y
    local before=#ic.parts
    local prev=ic.spans or {}
    for line in ic.lines do
        local a=1
        local active={}
        while a<=#line do
            local val=line:sub(a,a)
            local b=a
            while b<#line and line:sub(b+1,b+1)==val do b=b+1 end
            if val~="0" then
                local run=prev[a]
                if run and run.last==b and run.tone==val then
                    run.node.Size=xy(b-a+1,y-run.y+1)
                else
                    local node=box(host,"Ink",xy(a-1,y),xy(b-a+1,1),7,c,0,g,tonumber(val,16)/15)
                    ic.parts[#ic.parts+1]=node
                    run={last=b,tone=val,node=node,y=y}
                end
                active[a]=run
            end
            a=b+1
        end
        y=y+1
        prev=active
        if #ic.parts-before>=96 then
            ic.y,ic.spans=y,prev
            return false
        end
    end
    ic.lines,ic.group,ic.spans=nil,nil,nil
    if id>8 then
        pcall(function()
            local scale=Instance.new("UIScale") scale.Parent=host
            scale.Scale=zoom
            ic.scale=scale
        end)
    end
    g.amount=1
    return true
end
local nextMask=1
local function tint(ic,c)
    if ic.color==c then return end
    ic.color=c
    if ic.ring then ic.ring.Color=c end
    if ic.image then ic.image.ImageColor3=c return end
    for _,q in ipairs(ic.parts) do q.BackgroundColor3=c end
end
FX.badge=box(root,"SnowBadge",xy(16,10),xy(32,32),5,accent,11,scene,.96)
FX.logoLine=outline(FX.badge,accentLight,.72,1,scene)
gradient(FX.badge,hex("FFFFFF"),hex("8089D7"),64)
makeIcon(root,1,xy(21,15),accentLight)
FX.dayButton=box(root,"Day",ud(1,-46,0,10),xy(30,30),5,card,11,scene,.97)
FX.buildTag=label(root,"BuildTag",FX.release,ud(1,-224,0,10),xy(86,30),10,dim,true,center,scene)
FX.headerSplit=box(root,"Split",ud(1,-155,0,18),xy(1,14),6,dim,0,scene,.34)
FX.headerLine=box(root,"Horizon",xy(19,50),ud(1,-38,0,1),6,dim,0,scene,.20)
pcall(function()
    local fade=Instance.new("UIGradient")
    local kp=NumberSequenceKeypoint.new
    fade.Transparency=NumberSequence.new({kp(0,.68),kp(.14,.08),kp(.82,.08),kp(1,.68)})
    fade.Parent=FX.headerLine
end)
FX.paletteChip=box(root,"Palette",ud(1,-144,0,10),xy(90,30),5,card,11,scene,.97)
FX.chipLine=outline(FX.paletteChip,accent,.52,1,scene)
FX.dayLine=outline(FX.dayButton,dim,.34,1,scene)
FX.chipDot=box(FX.paletteChip,"Tone",xy(10,9),xy(12,12),6,accent,6,scene)
FX.chipGlass=gradient(FX.chipDot,paper,accent,64)
FX.chipName=label(FX.paletteChip,"ThemeName","",xy(27,0),xy(60,30),11,paper,true,left,scene)
local function centerOf(i) return round(PAD+STEP*(i-.5)) end
local pillX=centerOf(1)
FX.pillWidth=72
local pill=box(dock,"Selected",xy(pillX-36,5),xy(72,52),4,accent,16,FX.dockAlpha,.18)
local pillEdge=outline(pill,accentLight,.39,1,FX.dockAlpha)
FX.pillGlow=box(pill,"Lens",xy(20,0),xy(32,2),5,accentLight,1,FX.dockAlpha,.94)
for i=1,FX.dockCount do
    local t=tabs[i]
    t.cell=box(dock,t.name,xy(centerOf(i)-36,4),xy(72,54),5)
    t.focus,t.over=0,0
    t.caption=group(FX.dockAlpha,1)
    t.icon=makeIcon(t.cell,i+1,xy(23,7),i==1 and accentLight or dim)
    t.label=label(t.cell,"Caption",t.name,xy(-1,34),xy(74,15),10,dim,true,center,t.caption)
    pcall(function() t.label.TextTruncate=Enum.TextTruncate.AtEnd end)
end
-- Системные элементы всегда доступны, даже если островок свёрнут.
do
    FX.handles={}
    local settings=tabs[5]
    settings.focus,settings.over=0,0
    settings.icon=makeIcon(root,6,ud(0,9,1,-25),dim)
    settings.icon.fade=scene
    settings.icon.host.Name="SettingsGear"
    settings.icon.host.ZIndex=17
    for i=0,2 do
        for j=0,2-i do
            local dot=box(root,"ResizeDot",ud(1,-13-i*5,1,-13-j*5),xy(3,3),17,dim,3,scene,.94)
            FX.handles[#FX.handles+1]=dot
        end
    end
    -- Видимая ручка растяжения по центру верхней кромки (тянет верх окна).
    FX.topGrip=box(root,"ResizeGrip",ud(.5,-17,0,5),xy(34,3),17,dim,2,scene,.5)
    FX.sun=makeIcon(root,7,ud(1,-41,0,15),paper)
    FX.moon=makeIcon(root,8,ud(1,-41,0,15),ink)
    FX.sun.host.Size=xy(20,20)
    FX.moon.host.Size=xy(20,20)
    FX.sun.host.Visible=not theme.light
    FX.moon.host.Visible=theme.light
    FX.fold=box(root,"DockFold",ud(.5,-19,1,-17),xy(38,16),13)
    FX.foldArrow=box(FX.fold,"Chevron",xy(11,1),xy(16,14),14)
    FX.foldMarks={}
    for i=1,2 do
        FX.foldMarks[i]=box(FX.foldArrow,"Stroke",xy(i==1 and 2 or 7,6),xy(7,2),15,dim,1,scene,.94,i==1 and -32 or 32)
    end
    FX.dockLevel=theme.hiddenDock and 0 or 1
    -- Курсор компактнее: 13x13 вместо 19x19.
    local CURSOR=13
    FX.cursor=box(gui,"Pointer",xy(0,0),xy(CURSOR,CURSOR),99)
    FX.cursor.Visible=false
    FX.pointerParts={}
    for i=1,4 do
        local stroke=i<=2 and 4 or 2
        local long=i<=2 and CURSOR or CURSOR-1
        local w,h=i%2==1 and long or stroke,i%2==1 and stroke or long
        FX.pointerParts[i]=box(FX.cursor,"Stroke",xy((CURSOR-w)/2,(CURSOR-h)/2),xy(w,h),i<=2 and 101 or 102,
           i<=2 and ink or accent,1,scene,i<=2 and .84 or 1)
    end
    -- Некоторые плейсы двигают отдельный GuiObject поверх системного курсора.
    local state
    local names={cursor=true,mousecursor=true,mouseicon=true,customcursor=true,
        cursoricon=true,gamecursor=true,mousepointer=true,cursorimage=true,cursorgui=true,
        custommouse=true,mousegui=true,pointericon=true,menucursor=true,mouse=true,pointer=true}
    local function key(o) return tostring(o.Name):lower():gsub("[^a-z]","") end
    local function inspect(o)
        if not state or not o or o==gui or o==FX.pointerGui or state.seen[o] then return end
        state.seen[o]=true
        local k=key(o)
        if names[k] or k:match("cursor$") then
            local screen=o:IsA("ScreenGui")
            if screen or o:IsA("ImageLabel") or o:IsA("ImageButton") or o:IsA("Frame") or o:IsA("TextLabel") then
                local prop=screen and "Enabled" or "Visible"
                state.list[#state.list+1]={o,prop,o[prop],k=="pointer" or k=="mouse",false}
            end
        end
        for _,child in ipairs(o:GetChildren()) do
            if child~=gui then state.queue[#state.queue+1]=child end
        end
    end
    function FX.beginCursor()
        if state then return end
        state={list={},queue={},seen={},at=1,frames=0}
        pcall(function()
            local player=game:GetService("Players").LocalPlayer
            state.pg=player:FindFirstChildOfClass("PlayerGui") or player:FindFirstChild("PlayerGui")
            if not state.pg then return end
            state.queue[1]=state.pg
            local live=state
            state.event=state.pg.DescendantAdded:Connect(function(o)
                if state==live then live.queue[#live.queue+1]=o end
            end)
        end)
        pcall(function()
            state.changed=uis:GetPropertyChangedSignal("MouseIconEnabled"):Connect(function()
                if state and uis.MouseIconEnabled then uis.MouseIconEnabled=false end
            end)
        end)
    end
    local function hideIcon(v,x,y)
        local obj,prop=v[1],v[2]
        if not obj.Parent or not obj[prop] then return end
        if v[4] and not v[5] then
            local pos,size=obj.AbsolutePosition,obj.AbsoluteSize
            if not pos or not size or size.X>96 or size.Y>96 or
                x<pos.X-8 or y<pos.Y-8 or x>pos.X+size.X+8 or y>pos.Y+size.Y+8 then return end
        end
        obj[prop]=false v[5]=true
    end
    function FX.maskCursor(mx,my)
        if previousIcon~=nil and uis.MouseIconEnabled then pcall(function() uis.MouseIconEnabled=false end) end
        local s=state
        if not s then return end
        s.frames=s.frames+1
        if s.pg and not s.event and s.frames%240==0 and s.at>#s.queue then
            s.seen={} s.queue={s.pg} s.at=1
            for _,item in ipairs(s.list) do s.seen[item[1]]=true end
        end
        for i=1,24 do
            local o=s.queue[s.at]
            if not o then break end
            s.at=s.at+1 pcall(inspect,o)
        end
        for _,v in ipairs(s.list) do pcall(hideIcon,v,mx,my) end
    end
    function FX.endCursor()
        local s=state state=nil
        if not s then return end
        if s.event then pcall(function() s.event:Disconnect() end) end
        if s.changed then pcall(function() s.changed:Disconnect() end) end
        for _,v in ipairs(s.list) do
            if v[5] then pcall(function() if v[1].Parent then v[1][v[2]]=v[3] end end) end
        end
    end
    function FX.placeCursor(mx,my)
        if not CUSTOM_CURSOR then
            if FX.cursor.Visible then FX.cursor.Visible=false end
            return
        end
        if not mx or not my then FX.cursor.Visible=false return end
        if not FX.cursor.Visible then FX.cursor.Visible=true end
        mx,my=round(mx),round(my)
        if FX.mx~=mx or FX.my~=my then
            if FX.windows and #FX.windows>0 then FX.wake=.44 end
            FX.mx,FX.my=mx,my FX.cursor.Position=xy(mx-6,my-6)
        end
        FX.maskCursor(mx,my)
    end
    function FX.chrome(dt,recolor)
        local k=move(FX.dockLevel,theme.hiddenDock and 0 or 1,dt/.2)
        if k~=FX.dockLevel or FX.dockInit==nil then
            FX.dockLevel=k FX.dockInit=true
            local progress=smooth(k)
            dock.Visible=k>0
            dock.Position=ud(.5,-round(DOCK_W/2),1,round(GAP-12*(1-progress)))
            FX.foldArrow.Rotation=180*(1-progress)
            FX.dockAlpha.amount=progress
            FX.dockGlass.amount=progress
        end
        if recolor then
            local high=theme.light and hex("FBFDFF") or (theme.value and accent or hex("050507"))
            local low=not theme.light and not theme.value and paper or hex("08080D")
            for i,v in ipairs(FX.pointerParts) do v.BackgroundColor3=i<=2 and low or high end
            for _,v in ipairs(FX.handles) do v.BackgroundColor3=FX.muted end
            if FX.topGrip then FX.topGrip.BackgroundColor3=FX.muted end
            for _,v in ipairs(FX.foldMarks) do v.BackgroundColor3=FX.muted end
        end
    end
    function FX.toggleDay()
        theme.light=not theme.light
        theme.changed=true theme.unsaved=true
    end
    function FX.tintMode()
        if FX.mode==theme.light and not FX.restoreInk then return end
        FX.restoreInk=false
        FX.mode=theme.light
        local day=theme.light
        FX.sun.host.Visible=not day
        FX.moon.host.Visible=day
        FX.text=day and hex("191926") or paper
        FX.muted=day and hex("465367") or hex("BBC8E2")
        FX.track=day and hex("AABAD1") or hex("38445F")
        for _,info in ipairs(FX.fonts) do
            info[1].TextColor3=info[2] and FX.muted or FX.text
        end
        for _,node in ipairs(FX.surfaces) do
            local v=node[1]
            v.BackgroundColor3=day and node[3] or node[2]
        end
        for _,tab in ipairs(tabs) do
            tint(tab.icon,mix(FX.muted,paper,smooth(tab.focus)))
            for _,f in ipairs(tab.cards) do
                local function style(c)
                    if c and not c.direct then
                        c.track.BackgroundColor3=c.bar and FX.track or mix(FX.track,accent,smooth(c.level))
                        if not c.bar then c.knob.BackgroundColor3=mix(day and paper or dim,paper,smooth(c.level)) end
                    end
                end
                style(f.switch)
                for _,c in ipairs(f.options) do style(c) end
            end
        end
        for _,v in ipairs(theme.tiles) do v.ready=false end
        theme.prevHover=false
        theme.switch.knob.BackgroundColor3=mix(day and paper or dim,paper,smooth(theme.switch.level))
        for _,desc in ipairs({theme.speed,theme.opacity,theme.glow}) do desc.control.track.BackgroundColor3=FX.track end
        if dockGrad then dockGrad.Color=ColorSequence.new(rgb(255,255,255),day and hex("EFF0FB") or hex("CDCCDE")) end
    end
end
local function animateDock(dt,recolor)
    FX.chrome(dt,recolor)
    local button=tabs[5]
    local focus=move(button.focus,current==5 and 1 or 0,dt/.14)
    local hot=move(button.over,hover==5 and 1 or 0,dt/.12)
    if recolor or focus~=button.focus or hot~=button.over then
        button.focus,button.over=focus,hot
        tint(button.icon,mix(FX.muted,accentLight,smooth(max(focus,hot))))
    end
    if not dock.Visible then return end
    if pill.Visible~=(current~=5) then pill.Visible=current~=5 end
    local target=current==5 and pillX or centerOf(current)
    local width=72
    if pillX~=target or FX.pillWidth~=width then
        local oldPos,oldWidth=round(pillX-FX.pillWidth*.5),round(FX.pillWidth)
        pillX=approach(pillX,target,26,dt)
        FX.pillWidth=approach(FX.pillWidth,width,24,dt)
        if round(FX.pillWidth)~=oldWidth then pill.Size=xy(FX.pillWidth,52) end
        if round(pillX-FX.pillWidth*.5)~=oldPos then pill.Position=xy(pillX-FX.pillWidth*.5,5) end
    end
    for i=1,FX.dockCount do
        local t=tabs[i]
        local a=move(t.focus,i==current and 1 or 0,dt/.15)
        local h=move(t.over,i==hover and 1 or 0,dt/.15)
        if a~=t.focus or h~=t.over or recolor then
            local focus,hot=smooth(a),smooth(h)
            local lift=max(focus,hot)
            local y=7-round(2*lift)
            if t.lift~=y then t.icon.host.Position=xy(23,y) t.lift=y end
            local active=theme.light and mix(accentLight,ink,.31) or accentLight
            tint(t.icon,mix(FX.muted,active,lift))
            t.label.TextColor3=mix(FX.muted,FX.text,lift)
            t.focus,t.over=a,h
        end
    end
end
local HEADER, ROW = 38,24
local function setValue(def,v)
    if v==def.value then return end
    def.value=v
    FX.wake=.42
    if def.onChange then def.onChange(v) end
end
local function newSwitch(parent,def,g)
    local f=def.value and 1 or 0
    local track=box(parent,"Switch",ud(1,-45,0.5,-9),xy(34,18),6,mix(FX.track,accent,f),10,g)
    gradient(track,paper,hex("C9BEDC"),70)
    outline(track,paper,.115,1,g)
    local knob=box(track,"Knob",xy(2+16*f,2),xy(14,14),7,mix(dim,paper,f),7,g)
    outline(knob,ink,.2,1.3,g)
    local lit=group(g,f)
    box(track,"Light",xy(8,6),xy(2,6),7,paper,1,lit,.94)
    return {def=def,track=track,knob=knob,lit=lit,level=f,flex=collect~=nil}
end
local function slideValue(control,value)
    local d=control.def
    local n=d.min+clamp(value,0,1)*(d.max-d.min)
    local step=d.step or 1
    n=d.min+round((n-d.min)/step)*step
    setValue(d,clamp(n,d.min,d.max))
    control.readout.Text=FX.format(d)
end
local function newSlider(parent,d,g,inset)
    inset=inset or 96
    local at=collect and ud(0,inset,.5,-2) or ud(.42,0,.5,-2)
    local len=collect and ud(1,-inset-61,0,4) or ud(.58,-66,0,4)
    local track=box(parent,"Range",at,len,5,edge,2,g)
    local p=clamp((d.value-d.min)/(d.max-d.min),0,1)
    local bar=box(track,"Fill",xy(0,0),ud(p,0,1,0),6,accent,2,g)
    gradient(bar,hex("B798CA"),paper,0)
    local knob=box(track,"Thumb",ud(p,-5,0,-3),xy(10,10),7,paper,5,g)
    outline(knob,ink,.33,1.5,g)
    box(knob,"Core",xy(3,3),xy(4,4),8,ink,3,g,.58)
    local badge=box(parent,"Action",ud(1,-55,.5,-9),xy(45,18),6,edge,6,g,.73)
    local txt=label(parent,"Value",FX.format(d),ud(1,-55,0,0),xy(45,ROW),10,paper,true,center,g)
    return {def=d,track=track,bar=bar,knob=knob,readout=txt,level=p,flex=collect~=nil,inset=inset}
end
local function animateControl(c,dt)
    if c.direct then return end
    local target=c.def.value and 1 or 0
    if c.bar then
        local d=c.def
        target=clamp((d.value-d.min)/(d.max-d.min),0,1)
    end
    if c.level==target then return end
    local z=c.flex and zoom or 1
    if c.bar then
        c.level=approach(c.level,target,29,dt)
        c.bar.Size=ud(c.level,0,1,0)
        c.knob.Position=ud(c.level,round(-5*z),0,round(-3*z))
    else
        c.level=move(c.level,target,dt/0.165)
        local a=smooth(c.level)
        c.lit.amount=a
        c.track.BackgroundColor3=FX.switchTone(c.def,a)
        c.knob.BackgroundColor3=mix(theme.light and paper or dim,paper,a)
        c.knob.Position=xy((2+16*a)*z,2*z)
    end
end
-- Окна настроек живут в экранных координатах. У каждого своя позиция и свой набор элементов.
do
    local stack={}
    FX.windows=stack
    local function sortLayers()
        for i,p in ipairs(stack) do
            if p.rank~=i then p.host.ZIndex=10+i p.rank=i end
        end
        FX.popup=stack[#stack]
    end
    function FX.front(p)
        if p==stack[#stack] then return end
        for i,v in ipairs(stack) do
            if p==v then table.remove(stack,i) break end
        end
        stack[#stack+1]=p
        sortLayers()
    end
    function FX.hide(p,instant)
        FX.wake=.44
        local f=p.item
        p.open=false f.expanded=false
        if p.picker then p.picker.reset() end
        if f.def==FX.configs then FX.clearFields() end
        if instant then
            p.level=0 p.fade.amount=0 p.host.Visible=false
            for i,v in ipairs(stack) do
                if v==p then table.remove(stack,i) break end
            end
            sortLayers()
        end
    end
    function FX.hideAll()
        for i=#stack,1,-1 do FX.hide(stack[i],true) end
    end
    function FX.tray(f)
        local p={fade=group(scene,0),level=0,item=f}
        f.panel=p
        local g=p.fade
        local keep=collect
        collect=nil
        p.host=box(gui,"Floating",xy(0,0),xy(0,0),10)
        p.host.Visible=false
        p.root=box(p.host,"Inspector",xy(0,0),xy(278,1),2)
        p.root.Active=true
        p.root.ClipsDescendants=false
        pcall(function() p.scaler=Instance.new("UIScale") p.scaler.Parent=p.root end)
        p.surface=group(g,1)
        for i=1,2 do
            local pad=2*i*i
            box(p.root,"SoftShadow",xy(-pad,3-pad),ud(1,2*pad,1,2*pad),1,ink,18+pad,p.surface,.21/i)
        end
        p.bg=box(p.root,"Surface",xy(0,0),ud(1,0,1,0),2,panel,18,p.surface)
        gradient(p.bg,paper,hex("EBEEFA"),78)
        p.rim=outline(p.bg,accent,.60,1,p.surface)
        collect={}
        local heading=box(p.root,"Header",xy(6,5),ud(1,-12,0,32),3,card,12,g,.66)
        p.heading=heading
        p.dot=box(p.root,"Indicator",xy(16,16),xy(10,10),10,accent,3,g,1,45)
        outline(p.dot,dim,.4,1,g)
        p.title=label(p.root,"Label",f==theme and "Theme" or f.def.name,xy(36,0),ud(1,-82,0,42),14,paper,true,left,g)
        p.close=box(p.root,"Close",ud(1,-35,0,10),xy(22,22),12,edge,8,g,.54)
        for _,a in ipairs({45,-45}) do box(p.close,"Cross",xy(5,10),xy(12,2),13,paper,1,g,.92,a) end
        f.details=group(g,1)
        f.tray=box(p.root,"Options",xy(0,0),ud(1,0,1,0),4)
        if f~=theme and not f.def.actions and f.def~=FX.accs and not f.def.combat then
            p.needsPicker=true
        end
        collect=keep
    end
    local function place(p,W,H)
        local owner=p.item.owner
        if owner and owner.freeX then
            local y=owner.freeY+owner.h+10
            if y+p.h>H-5 then y=owner.freeY-10-p.h end
            if y>=5 then return owner.freeX,y end
        end
        local right=win.x+win.w+12
        local left=win.x-p.w-12
        local y=clamp(win.y+48,6,max(6,H-p.h-6))
        if p.choices then
            local pair=p.h+10+px(p.choices.deck.height)*p.factor
            y=clamp(round(win.y+(win.h+FOOT-pair)*.5),6,max(6,H-pair-6))
        end
        local function available(x)
            if x<6 or x+p.w>W-6 then return false end
            for _,v in ipairs(stack) do
                if v~=p and v.open and v.freeX and abs(v.freeX-x)<(p.w+v.w)/2 and
                  v.freeY<y+p.h and y<v.freeY+v.h then return false end
            end
            return true
        end
        if available(right) then return right,y end
        if available(left) then return left,y end
        local n=(max(1,p.rank)-1)%6
        return clamp(right,6,max(6,W-p.w-6))-n*22,y+n*34
    end
    function FX.layout(p)
        local W,H=sw/unit,sh/unit
        local width,height=px(278),px(FX.panelHeight(p.item))
        local scale=p.scaler and max(.1,min(unit,(sw-14)/width,(sh-14)/height)) or 1
        local pair=p.choices and p.choices.deck or (p.item.owner and p.item.owner.item)
        if p.scaler and pair then scale=max(.1,min(scale,(sh-26)/(height+px(FX.panelHeight(pair))))) end
        if scale~=p.scale then
            p.scale=scale
            if p.scaler then p.scaler.Scale=scale end
        end
        p.factor=scale/unit
        p.w,p.h=width*p.factor,height*p.factor
        if not p.freeX then p.freeX,p.freeY=place(p,W,H) end
        p.freeX=clamp(p.freeX,4,max(4,W-p.w-4))
        p.freeY=clamp(p.freeY,4,max(4,H-p.h-4))
        p.x,p.y=p.freeX-win.x,p.freeY-win.y
        local xx=round(p.freeX*unit)
        local yy=round(p.freeY*unit+6*(1-smooth(p.level)))
        if p.lx~=xx or p.ly~=yy then p.host.Position=xy(xx,yy) p.lx=xx p.ly=yy end
        if p.lw~=width or p.lh~=height then p.root.Size=xy(width,height) p.lw=width p.lh=height end
        p.surface.amount=max(.88,windowAlpha.amount)
    end
    function FX.show(f)
        FX.wake=.44
        local p=f.panel
        if p.open then
            if p==stack[#stack] or (p.choices and p.choices.deck.panel==stack[#stack]) then FX.hide(p) else FX.front(p) end
            return
        end
        if p.needsPicker then
            local first=#sizes+1
            FX.makePicker(p)
            p.needsPicker=nil
            FX.restoreInk=true
            if zoom~=1 then
                for j=first,#sizes do
                    local v=sizes[j]
                    v.o.Position=scaled(v.pos)
                    v.o.Size=scaled(v.size)
                    if v.text then v.o.TextSize=px(v.text) end
                    if v.corner then v.corner.CornerRadius=UDim.new(0,px(v.r)) end
                end
            end
        end
        if f.def and f.def.combat then FX.syncAim(f,true) end
        p.open=true f.expanded=true p.host.Visible=true
        FX.front(p)
        FX.layout(p)
        if p.choices and not p.choices.deck.panel.open then FX.show(p.choices.deck) end
        theme.changed=true
    end
    function FX.dockPanels()
        for i,p in ipairs(stack) do p.freeX=nil end
        for i,p in ipairs(stack) do if not p.item.owner then FX.layout(p) end end
        for i,p in ipairs(stack) do if p.item.owner then FX.layout(p) end end
    end
    function FX.tickPanel(dt)
        for i=#stack,1,-1 do
            local p=stack[i]
            local f=p.item
            p.level=move(p.level,p.open and 1 or 0,dt/(p.open and .15 or .1))
            p.fade.amount=smooth(p.level)
            if p.level==0 and not p.open then FX.hide(p,true)
            else
                if p.open then
                    if p.picker then p.picker.paint(f) end
                    if f.def==FX.configs then FX.syncProfiles(dt) end
                    if f.gallery then f.animate(dt) end
                    if f.def and f.def.combat then FX.syncAim(f) end
                    if f~=theme then for _,c in ipairs(f.visibleRows or f.options) do animateControl(c,dt) end end
                end
                if p.over~=p.lastOver or p.light~=theme.light then
                    p.close.BackgroundColor3=p.over and mix(FX.track,accent,.72) or FX.track
                    p.lastOver=p.over p.light=theme.light
                end
                FX.layout(p)
            end
        end
    end
end
-- Выбор произвольного цвета. 0 — исходный цвет, 1 — тема, остальные значения — RGB + 2.
do
    local white,black=rgb(255,255,255),rgb(0,0,0)
    local defaults={wings=hex("DCE6F5"),scope=white,hat=hex("FF3163"),halo=hex("FFDA80"),
        visor=hex("64DDFF"),pouch=hex("B488FA"),bands=hex("78E9EE"),models=white,winter=white,grenade=white}
    function FX.color(d,base)
        if not d.paint or d.paint==0 then return base or defaults[d.id] or accent end
        if d.paint==1 then return accent end
        if d.lastPaint~=d.paint then
            local n=d.paint-2
            d.lastPaint=d.paint
            d.custom=rgb(floor(n/65536)%256,floor(n/256)%256,n%256)
        end
        return d.custom
    end
    -- Кнопка всегда следует теме. Цвет эффекта применяется только к нему самому.
    function FX.switchTone(d,a)
        return mix(FX.track,accent,a)
    end
    local function hsv(h,s,v)
        local function channel(offset)
            local k=(h*6+offset)%6
            return v*(1-s*clamp(min(k,4-k),0,1))
        end
        return Color3.new(channel(5),channel(3),channel(1))
    end
    local function split(c)
        local x,y,z=c.R,c.G,c.B
        local v,lo=max(x,y,z),min(x,y,z)
        local delta=v-lo
        if delta<.000001 then return nil,0,v end
        local h=v==x and (y-z)/delta or v==y and 2+(z-x)/delta or 4+(x-y)/delta
        return (h/6)%1,delta/v,v
    end
    local function pack(c) return round(255*c.R)*65536+round(255*c.G)*256+round(255*c.B) end
    function FX.field(parent,name,hint,x,y,w,h,grouping)
        local b=box(parent,"Action",xy(x,y),xy(w,h),9,edge,8,grouping,.63)
        outline(b,dim,.25,1,grouping)
        local t=Instance.new("TextBox")
        t.Name=name t.Text="" FX.bindText(t,hint,"PlaceholderText")
        t.Active=true t.ClearTextOnFocus=false t.MultiLine=false
        t.BorderSizePixel=0 t.BackgroundTransparency=1
        t.TextColor3=paper t.PlaceholderColor3=dim
        t.TextXAlignment=center t.Font=fallbackBold t.TextSize=12
        if regular then pcall(function() t.FontFace=regular end) end
        local pos,size=xy(3,0),ud(1,-6,1,0) t.Position=pos t.Size=size t.ZIndex=10
        measure(t,pos,size,nil,nil,12)
        FX.fonts[#FX.fonts+1]={t,false}
        bind(grouping,t,"TextTransparency")
        pcall(function() t.ClipsDescendants=true t.RichText=false end)
        t.Parent=b
        return t
    end
    function FX.button(parent,title,x,y,w,g)
        local b=box(parent,"Action",xy(x,y),xy(w,25),9,edge,8,g,.96)
        outline(b,dim,.24,1,g)
        gradient(b,paper,hex("DBD4E9"),81)
        local t=label(b,"Key",title,xy(0,0),ud(1,0,1,0),11,paper,true,center,g)
        t.ZIndex=10
        return b,t
    end
    function FX.panelHeight(f)
        if f.gallery then return f.accHeight or f.height end
        if f==theme then return themeHeight+fxHeight+6 end
        if f.def==FX.configs then return FX.configHeight() end
        if f.def.combat then return f.aimHeight or 220 end
        return 42+#f.options*ROW+(f.def.combat and 7 or 194)
    end
    function FX.makePicker(p)
        local k={h=0,s=1,v=1}
        p.picker=k
        local g=p.fade
        collect={}
        k.root=box(p.root,"Colors",xy(0,0),xy(278,192),10)
        k.root.Visible=false
        k.well=box(k.root,"Action",xy(7,0),xy(264,184),9,edge,13,g,.255)
        outline(k.well,dim,.134,1,g)
        local colorTitle=label(k.root,"Title","Effect color",xy(16,1),xy(196,24),11,paper,true,left,g)
        colorTitle.ZIndex=10
        k.sv=box(k.root,"Saturation",xy(14,29),xy(148,148),10,white,9,g)
        k.grad=gradient(k.sv,white,rgb(255,0,0),0)
        local shade=box(k.sv,"Value",xy(0,0),ud(1,0,1,0),11,black,9,g)
        local rail=box(k.root,"Spectrum",xy(171,29),xy(15,148),10,white,8,g)
        local ready=pcall(function()
            local a=Instance.new("UIGradient")
            a.Transparency=NumberSequence.new(1,0) a.Rotation=90 a.Parent=shade
            local points={}
            for i=0,6 do points[i+1]=ColorSequenceKeypoint.new(i/6,hsv(i/6,1,1)) end
            local b=Instance.new("UIGradient") b.Rotation=90 b.Color=ColorSequence.new(points) b.Parent=rail
        end)
        if not ready or not k.grad then
            -- Запасной режим для клиентов без UIGradient.
            shade.Visible=false
            k.grid={}
            for i=0,9 do
                for j=0,9 do
                    local tile=box(k.sv,"HueTile",ud(j/10,0,i/10,0),ud(.1,0,.1,0),11,white,0,g)
                    k.grid[#k.grid+1]={tile,j/9,1-i/9}
                end
            end
            for i=0,17 do box(rail,"Hue",ud(0,0,i/18,0),ud(1,0,1/18,0),11,hsv(i/18,1,1),0,g) end
        end
        k.point=box(k.sv,"Mark",xy(0,0),xy(10,10),14,nil,6)
        outline(k.point,white,.99,2,g)
        local inner=box(k.point,"Core",xy(2,2),xy(6,6),15,nil,4)
        outline(inner,black,.66,1,g)
        k.bar=box(rail,"Mark",xy(-2,0),xy(19,4),14,white,2,g)
        outline(k.bar,black,.68,1,g)
        k.sample=box(k.root,"Color",xy(196,29),xy(68,39),10,white,8,g)
        outline(k.sample,paper,.44,1,g)
        local gem=box(k.sample,"Spark",xy(51,7),xy(8,8),14,paper,2,g,.8,45)
        box(gem,"Inner",xy(2,2),xy(4,4),15,ink,2,g,.4)
        k.input=FX.field(k.root,"Hex","HEX",196,75,68,25,g)
        k.sync=FX.button(k.root,"Sync",196,116,68,g)
        k.auto=FX.button(k.root,"Default",196,152,68,g)
        collect=nil
        function k.reset()
            k.edit=false k.manual=false
            pcall(function() k.input:ReleaseFocus() end)
        end
        local function applyHex()
            if not k.item then return end
            local x=k.input.Text:match("^%s*#?(%x%x%x%x%x%x)%s*$")
            if x and x:upper()~=k.hex then k.item.paint=tonumber(x,16)+2 FX.wake=.2 end
            k.input.Text="#"..(k.hex or "FFFFFF")
        end
        pcall(function() k.input.Focused:Connect(function() k.edit=true end)
            k.input.FocusLost:Connect(function() k.edit=false applyHex() end) end)
        function k.paint(f)
            local d=f.def
            local first=k.item~=d
            local color=FX.color(d)
            if first or k.zoom~=zoom then
                k.root.Position=xy(0,px(44+#f.options*ROW)) k.root.Visible=true
                k.zoom=zoom k.item=d k.need=true k.edit=false
            end
            if not k.edit and not first and k.input.Text~="#"..(k.hex or "") and not input.is_typing() then
                applyHex()
                color=FX.color(d)
            end
            if not k.need and k.last==color and k.code==d.paint and k.light==theme.light then return end
            if not k.manual then
                local h,s,v=split(color)
                k.h,k.s,k.v=h or k.h,s,v
            end
            k.last,k.code,k.light,k.need,k.manual=color,d.paint,theme.light,false,false
            k.hex=string.format("%06X",pack(color))
            k.display="#"..k.hex
            if not k.edit then k.input.Text=k.display end
            k.sample.BackgroundColor3=color
            k.point.Position=ud(k.s,-px(5),1-k.v,-px(5))
            k.bar.Position=ud(0,-px(2),k.h,-px(2))
            if k.grid then
                for _,r in ipairs(k.grid) do r[1].BackgroundColor3=hsv(k.h,r[2],r[3]) end
            else
                k.grad.Color=ColorSequence.new(white,hsv(k.h,1,1))
            end
            k.sync.BackgroundColor3=mix(FX.track,accent,d.paint==1 and .45 or 0)
            k.auto.BackgroundColor3=mix(FX.track,accent,d.paint==0 and .39 or 0)
            p.dot.BackgroundColor3=color
        end
        function k.drag(which,x,y)
            local u,v=(x-p.x)/zoom/p.factor,(y-p.y)/zoom/p.factor-44-#p.item.options*ROW
            if which=="hue" then k.h=clamp((v-29)/148,0,1)
            else k.s=clamp((u-14)/148,0,1) k.v=1-clamp((v-29)/148,0,1) end
            k.item.paint=pack(hsv(k.h,k.s,k.v))+2
            k.manual,k.need=true,true
        end
        function k.pick(u,v,x,y)
            if u>=193 and u<268 then
                if v>=114 and v<144 then k.item.paint=1
                elseif v>=150 and v<180 then k.item.paint=0
                elseif v>=72 and v<=103 then pcall(function() k.input:CaptureFocus() end) end
            elseif v>=25 and v<=181 and u>=10 then
                local mode=u>=167 and "hue" or "sv"
                grab={color=mode,picker=k}
                k.drag(mode,x,y)
            end
        end
    end
end
-- Каталог вариантов — самостоятельное окно со своим положением и порядком наложения.
function FX.makeChoices(f,c)
    local mode=f.def.id
    local names=c.def.labels
    local title=mode=="trail" and "Trail origin" or "Avatar styles"
    local deck={def={name=title,actions=true},options={},gallery=true,owner=f.panel}
    local colCount=(mode=="trail" or #names<=4) and 2 or 3
    local rowW=colCount==3 and 78 or 121
    local rowH=mode=="models" and 78 or 66
    deck.height=(mode=="models" and 24 or 0)+43+math.ceil(#names/colCount)*(rowH+8)+6
    FX.tray(deck)
    local p=deck.panel
    local g=deck.details
    local list={deck=deck,items={}}
    f.panel.choices=list
    local hues=mode=="trail" and {"62C3FF","F18CFF","FACA70","69E6BE"} or {"85D9FF","A999FC","FFB46B","96E4FF","E499BD","FFAE68"}
    if mode=="models" then
        list.status=label(deck.tray,"Status","",xy(6,deck.height-29),xy(266,22),10,dim,true,center,g)
    end
    local function art(parent,tint,i)
        local white=rgb(255,255,255)
        local bright=mix(tint,white,.66)
        local ink=hex("161521")
        local base=box(parent,"Art",ud(.5,0,0,mode=="models" and 29 or 23),xy(0,0),6)
        local function dash(x,y,w,h,tone,a,alpha,r,z)
            return box(base,"Detail",xy(x-w/2,y-h/2),xy(w,h),z or 7,tone,r or 2,g,alpha or 1,a)
        end
        local function disc(x,y,r,tone,alpha,z)
            return dash(x,y,r*2,r*2,tone,0,alpha,r,z)
        end
        if mode=="models" and i>=4 then
            -- Локальные значки остаются видимыми даже без доступа к миниатюрам Store.
            local dark=hex("252638")
            local blush=hex("FF859C")
            for _,k in ipairs({-1,1}) do
                dash(k*11,-10,12,22,bright,-k*28,1,6)
                dash(k*11,-10,6,14,tint,-k*28,1,4)
            end
            disc(0,1,16,bright)
            dash(0,3,29,23,white,0,1,11)
            for _,k in ipairs({-1,1}) do
                dash(k*6,1,4,7,dark,0,1,2)
                dash(k*9,6,5,2,blush,0,1,2)
            end
            disc(0,6,1.7,dark)
            if i==4 then
                dash(0,-12,7,13,white,-25,1,4)
                for _,k in ipairs({-1,1}) do dash(k*9,13,13,5,tint,-k*23,1,3) end
            elseif i==5 then
                dash(0,-12,28,12,hex("C82546"),0,1,6)
                dash(3,-7,34,4,hex("F44861"),0,1,2)
                dash(-2,-13,6,6,white,16,1,1)
                dash(-2,-13,2.4,2.4,dark,16,1,1)
                disc(0,17,3,hex("FFD16A"))
            else
                for _,k in ipairs({-1,1}) do
                    disc(k*7,1,6.6,dark)
                    disc(k*7,1,5.1,white)
                    dash(k*6,1,3.8,6,dark,0,1,2)
                end
                dash(0,0,3,2,dark)
                for j=0,6 do dash(0,-11-j*1.9,14-j*1.8,2.8,j==3 and white or hex("FF974B"),0,1,1) end
                dash(0,-10,20,3,hex("FF974B"),0,1,2)
            end
        elseif mode=="trail" then
            disc(0,-11,5,bright,.7)
            dash(0,0,12,12,bright,0,.62)
            for _,side in ipairs({-1,1}) do
                dash(side*10,0,5,12,bright,0,.58)
                dash(side*3.5,12,5,10,bright,0,.6)
            end
            local y=({-4,5,-15,15})[i]
            dash(14,y,26,2,tint,0,.95)
            disc(0,y,6,tint,.42) disc(0,y,3,white)
            disc(30,y,2,tint,.72) disc(36,y,1,tint,.44)
        else
            if i~=3 then
                for _,side in ipairs({-1,1}) do
                    dash(side*12,1,7,12,tint,-side*28,.84)
                    dash(side*5,18,8,13,bright,0,.86)
                end
                dash(0,5,18,18,tint,0,.96,4)
                dash(0,-3,8,4,ink,0,1,2,8)
                dash(0,7,8,2,bright,0,1,1,9)
            end
            if i~=2 then
                local y=i==1 and -15 or 3
                dash(0,y,22,12,bright,0,.96,6)
                dash(0,y+5,32,5,tint,0,1,3,9)
                dash(0,y+1,22,3,tint,0,.7,1,9)
            end
        end
    end
    -- Оставшиеся стили сохраняют свою прежнюю миниатюру и цвет.
    local looks=mode=="models" and {1,4,5,6} or nil
    for i,name in ipairs(names) do
        local x=14+(i-1)%colCount*(rowW+8)
        local y=43+floor((i-1)/colCount)*(rowH+8)
        local look=looks and looks[i] or i
        local tint=hex(hues[look] or hues[i])
        local tile=box(deck.tray,"Variant",xy(x,y),xy(rowW,rowH),5,card,11,g)
        local rim=outline(tile,tint,.96,1,g)
        gradient(tile,paper,hex("BCB7D1"),76)
        -- Миниатюры готовятся по одной при запуске. Сами кнопки доступны сразу.
        local index=look
        FX.pending[#FX.pending+1]=function()
            collect={}
            art(tile,tint,index)
            collect=nil
            g.last=nil
        end
        local caption=mode=="models" and ({[4]="Kemono",[5]="Catboy",[6]="Dragon"})[look] or name
        local text=label(tile,"Name",caption,xy(0,rowH-24),ud(1,0,0,21),mode=="trail" and 11 or 10,paper,true,center,g)
        text.ZIndex=10
        local mark=group(g,0)
        local tick=box(tile,"Selected",ud(1,-19,0,5),xy(14,14),11,tint,7,mark)
        box(tick,"Tick",xy(2,7),xy(5,2),12,hex("161522"),1,mark,1,44)
        box(tick,"Tick",xy(5,6),xy(7,2),12,hex("161522"),1,mark,1,-46)
        list.items[i]={x=x,y=y,tile=tile,tint=tint,rim=rim,text=text,mark=mark,level=0,hover=0}
    end
    function deck.hit(x,y,click)
        for i,v in ipairs(list.items) do
            if x>=v.x and x<v.x+rowW and y>=v.y and y<v.y+rowH then
                deck.over=i
                if click then
                    if mode=="models" and i==c.def.value and FX.catalog[i] and FX.creatorError then
                        FX.retry=(FX.retry or 0)+1
                    end
                    setValue(c.def,i)
                    c.readout.Text=FX.format(c.def)
                end
                return
            end
        end
    end
    function deck.animate(dt)
        local selected=c.def.value
        local light=FX.mode
        if list.status then
            local name=FX.catalog[selected]
            local status=(FX.models.value and FX.creatorId==name and FX.creatorState) or "Built in"
            local message=name and (name.." · "..FX.tr(status)) or ("Litvin · "..FX.tr("Built in"))
            if list.status.Text~=message then list.status.Text=message end
        end
        for i,v in ipairs(list.items) do
            local a=move(v.level,i==selected and 1 or 0,dt/.14)
            local h=move(v.hover,deck.over==i and 1 or 0,dt/.11)
            if a~=v.level or h~=v.hover or v.light~=light or not v.ready then
                v.level,v.hover,v.light,v.ready=a,h,light,true
                v.mark.amount=smooth(a)
                local bg=light and hex("F0EEF6") or hex("282533")
                v.tile.BackgroundColor3=mix(bg,v.tint,.047+.13*smooth(a)+.082*smooth(h))
                if v.rim then v.rim.Color=mix(bg,v.tint,.14+.86*smooth(a)+.28*h*(1-a)) end
                v.text.TextColor3=light and hex("252437") or mix(hex("DCDCEC"),paper,max(a,h))
            end
        end
        if list.current~=selected or list.light~=light then
            list.current,list.light=selected,light
            p.dot.BackgroundColor3=list.items[selected].tint
            c.readout.Text=FX.format(c.def)
        end
    end
    function list.toggle()
        if p.open then FX.hide(p)
        else FX.show(deck) end
    end
end
function FX.language(code)
    if FX.lang==code then return end
    FX.lang=code
    for _,v in ipairs(FX.words) do v[1][v[3]]=FX.tr(v[2]) end
    title.Text=FX.tr(tabs[current].name)
    theme.unsaved,theme.changed=true,true
    for _,v in ipairs(FX.list) do
        for _,q in ipairs(v.options) do
            if q.labels and q.control then q.control.readout.Text=FX.format(q) end
        end
    end
    local P=FX.profiles
    if P and P.status then
        P.dirty=true P.status.Text=FX.tr(P.message or "")
        FX.configs.status.Text=P.names[P.idx] or FX.tr("Profiles")
    end
end
local function buildThemes(t)
    collect={}
    local f=theme
    local g=t.fade
    f.full,f.height=themeHeight,HEADER
    local row=box(t.page,"Language",xy(0,0),ud(1,-4,0,44),4,card,12,g,.12)
    outline(row,dim,.17,1,g)
    gradient(row,paper,hex("DFDEEE"),41)
    FX.languages={row=row,level=FX.lang=="ru" and 1 or 0}
    local translate=box(row,"LangIcon",xy(10,8),xy(28,28),6,edge,9,g)
    local a=label(translate,"Mark","A",xy(0,0),xy(28,28),15,paper,true,center,g)
    FX.languages.icon=translate
    FX.languages.initial=a
    label(row,"Key","Language",xy(48,0),xy(126,44),13,paper,true,left,g)
    local opts=box(row,"Switch",ud(1,-214,0,6),xy(208,32),5,edge,10,g,.66)
    local langs=FX.languages
    langs.bg=opts
    langs.selected=box(opts,"Selected",xy(3+101*langs.level,3),xy(101,26),6,accent,8,g,.8)
    langs.en=label(opts,"En","English",xy(3,0),xy(101,32),12,paper,true,center,g)
    langs.ru=label(opts,"Ru","Русский",xy(104,0),xy(101,32),12,paper,true,center,g)
    FX.tray(f)
    local sw=box(f.panel.root,"Enabled",ud(1,-89,0,4),xy(50,34),12)
    f.switch=newSwitch(sw,f,f.panel.fade)
    local details=f.details
    for i,name in ipairs({"STATIC","ANIMATED"}) do
        label(f.tray,"Category",name,xy(15,i==1 and staticTop-24 or animatedTop-24),xy(110,24),10,dim,true,left,details)
    end
    for i,p in ipairs(themes) do
        local v={hot=0,selected=(f.value and i==f.index) and 1 or 0}
        local y=rowTop(i)
        local main=box(f.tray,p.name,xy(8,y),ud(1,-16,0,rowPitch-2),5,panel,9,details,.9)
        outline(main,p.colors[1],.21,1,details)
        v.frame=main
        v.fill=box(main,"Sample",ud(1,-95,0,7),xy(62,12),6,p.period and p.colors[1] or p.colors[2],6,details)
        if p.period then
            v.grad=gradient(v.fill,p.colors[1],p.colors[3],22)
            if v.grad then
                local ok=pcall(function()
                    local nodes={}
                    for j,c in ipairs(p.colors) do
                        nodes[j]=ColorSequenceKeypoint.new((j-1)/(#p.colors-1),c)
                    end
                    v.grad.Color=ColorSequence.new(nodes)
                    -- Если клиент выбросил последовательность, оставляем базовый цвет темы.
                    if #v.grad.Color.Keypoints~=#p.colors then error("gradient dropped") end
                    v.fill.BackgroundColor3=rgb(255,255,255)
                end)
                if not ok then pcall(function() v.grad:Destroy() end) v.grad=nil end
            end
        else
            -- Один плавный трёхцветный образец вместо трёх налезающих друг на друга пилюль.
            v.grad=gradient(v.fill,p.colors[1],p.colors[3],22)
            local shown=false
            if v.grad then
                shown=pcall(function()
                    local kp=ColorSequenceKeypoint.new
                    v.grad.Color=ColorSequence.new({kp(0,p.colors[1]),kp(.5,p.colors[2]),kp(1,p.colors[3])})
                    if #v.grad.Color.Keypoints~=3 then error("gradient dropped") end
                    -- Градиент умножается на цвет рамки: под него нужен чистый белый.
                    v.fill.BackgroundColor3=rgb(255,255,255)
                end)
            end
            if not shown then
                if v.grad then pcall(function() v.grad:Destroy() end) end
                v.grad=nil
                v.fill.BackgroundColor3=p.colors[2]
            end
        end
        v.text=label(main,"Name",p.name,xy(10,0),ud(1,-108,1,0),12,paper,true,left,details)
        v.mark=group(details,v.selected)
        v.badge=box(v.fill,"Chosen",xy(68,-3),xy(18,18),9,ink,9,v.mark,.72)
        box(v.badge,"Tick",xy(4,9),xy(5,2),10,paper,1,v.mark,1,45)
        box(v.badge,"Tick",xy(7,8),xy(8,2),10,paper,1,v.mark,1,-47)
        f.tiles[i]=v
    end
    local fx=box(f.tray,"Motion",xy(0,themeHeight),ud(1,0,0,fxHeight),5,card,13,details,.9)
    f.footer=fx
    label(fx,"Effects","Effects",xy(13,0),xy(90,32),13,paper,true,left,details)
    f.reset=label(fx,"Reset","Reset",ud(1,-54,0,0),xy(46,32),11,dim,false,center,details)
    for i,d in ipairs({f.speed,f.glow,f.opacity}) do
        local w=box(fx,d.name,xy(0,39+(i-1)*ROW),ud(1,0,0,ROW),6)
        d.group=group(details,1)
        label(w,"Label",d.name,xy(13,0),xy(92,ROW),11,paper,true,left,d.group)
        d.control=newSlider(w,d,d.group,112)
        d.control.readout.TextColor3=paper
    end
    collect=nil
end
local function reflow(force)
    -- Содержимое окна больше не масштабируется от его размера: ресайз только добавляет
    -- свободное место, поэтому элементы не съезжают и не наслаиваются друг на друга.
    zoom=1
    if FX.placeDay then FX.placeDay() end
end
local function animateTheme(f,dt)
    local a=move(f.level,f.expanded and 1 or 0,dt/.19)
    if a~=f.level or f.resized then
        f.resized=false
        f.height=px(HEADER)
        -- Палитру открывает только кнопка в шапке.
        f.level=a
    end
    local over=f.hover
    if f.prevHover~=over then
        f.reset.TextColor3=over=="reset" and FX.text or FX.muted
        f.prevHover=over
    end
    local L=FX.languages
    local pos=move(L.level,FX.lang=="ru" and 1 or 0,dt/.19)
    if pos~=L.level or L.zoom~=zoom then
        L.level,L.zoom=pos,zoom
        L.selected.Position=xy(px(3+101*smooth(pos)),px(3))
    end
    animateControl(f.switch,dt)
    if a==0 then return end
    f.speed.group.amount=1
    f.glow.group.amount=1
    animateControl(f.speed.control,dt)
    animateControl(f.glow.control,dt)
    animateControl(f.opacity.control,dt)
    for i,v in ipairs(f.tiles) do
        local h=move(v.hot,over==i and 1 or 0,dt/0.13)
        local k=move(v.selected,f.value and i==f.index and 1 or 0,dt/0.16)
        local p=themes[i]
        if k~=v.selected or h~=v.hot or not v.ready then
            v.frame.BackgroundColor3=mix(mix(card,FX.track,.09+.55*smooth(h)),p.colors[1],smooth(k)*.35)
            v.text.TextColor3=mix(FX.muted,FX.text,max(h,k))
            v.mark.amount=smooth(k)
            v.hot,v.selected,v.ready=h,k,true
        end
        if v.grad and p.period and (k>0 or h>0 or v.rotated) then
            local angle=22+smooth(k)*115*math.sin(f.phase*math.pi*2)+20*smooth(h)
            if v.angle~=angle then v.grad.Rotation=angle v.angle=angle end
            v.rotated=k>0 or h>0
        end
    end
end
function FX.resetTheme()
    theme.light=false theme.hiddenDock=false
    theme.speed.value,theme.glow.value=100,60
    theme.opacity.value=windowDefault
    theme.opacity.control.readout.Text=windowDefault.."%"
    theme.speed.control.readout.Text="100%"
    theme.glow.control.readout.Text="60%"
    selectTheme(1,true)
end
do
    local d=FX.configs
    -- Стабильные номера в локальных профилях и F2. Удалённые 4–6 не назначаем другим моделям.
    -- Номер 9 зарезервирован для файла White Fox. Dragon Kemono имеет собственный ключ 10.
    local modelKeys={1,7,8,10}
    -- Профили, сохранённые на удалённых стилях Outfit/Hat only, открываются на Litvin.
    local legacyModel={[2]=1,[3]=1}
    local modelSlots={}
    for slot,key in ipairs(modelKeys) do modelSlots[key]=slot end
    local function snapshot()
        local data={version=2,theme={accessories=FX.accs.value,index=theme.index,enabled=theme.value,hudPos=theme.hudPos,keysPos=theme.keysPos,
            light=theme.light,hiddenDock=theme.hiddenDock,physics=2,speed=theme.speed.value,glow=theme.glow.value,opacity=theme.opacity.value}}
        for _,entry in ipairs(FX.list) do
            local row={enabled=entry.value,rgb=entry.paint,on=entry.onColor,off=entry.offColor}
            for _,p in ipairs(entry.options) do row[p.name]=p.value end
            if entry==FX.models then row.Litvin=modelKeys[row.Litvin] end
            data[entry.id]=row
        end
        return data
    end
    local function apply(p,v)
        if type(v)~=type(p.value) then return end
        if type(v)=="number" then
            if v~=v or v<p.min or v>p.max then return end
            local step=p.step or 1
            v=clamp(p.min+round((v-p.min)/step)*step,p.min,p.max)
        end
        setValue(p,v)
        if p.control and p.control.readout then p.control.readout.Text=FX.format(p) end
    end
    local function restore(data)
        if grab and grab.hud then grab=nil end
        FX.restorePlacement(data and data.theme)
        setValue(FX.accs,not (data and type(data.theme)=="table" and data.theme.accessories==false))
        theme.unsaved=true
        for _,entry in ipairs(FX.list) do
            local row=data and data[entry.id]
            if type(row)=="table" then
                entry.paint=type(row.rgb)=="number" and row.rgb>=0 and row.rgb<=16777217 and floor(row.rgb) or 0
                local function tint(n)
                    return type(n)=="number" and n>=0 and n<=16777217 and floor(n) or 0
                end
                entry.onColor,entry.offColor=tint(row.on),tint(row.off)
                for _,p in ipairs(entry.options) do
                    local old=entry==FX.grenade and (type(data.theme)~="table" or data.theme.physics~=2)
                    if old and (p.name=="Speed" or p.name=="Fuse" or p.name=="Friction" or p.name=="Gravity") then
                        apply(p,p.initial)
                    elseif entry==FX.hud and p==entry.options[1] and row[p.name]==nil then apply(p,row.Gauges)
                    elseif entry==FX.hud and p==entry.options[7] and row[p.name]==nil then apply(p,false)
                    elseif entry==FX.models and p==entry.options[1] then apply(p,modelSlots[row.Litvin] or legacyModel[row.Litvin] or p.initial)
                    elseif (entry==FX.models or entry==FX.trail) and row[p.name]==nil then apply(p,p.initial)
                    else apply(p,row[p.name]) end
                end
                if entry==FX.models and row.Litvin~=nil and not (modelSlots[row.Litvin] or legacyModel[row.Litvin]) then apply(entry,false)
                else apply(entry,row.enabled) end
            elseif not data or entry==FX.horns or entry.gear or entry.combat then
                entry.paint,entry.onColor,entry.offColor=0,0,0
                for _,p in ipairs(entry.options) do apply(p,p.initial) end
                apply(entry,entry==FX.hud)
            end
        end
        local u=data and data.theme
        if not data then FX.resetTheme()
        elseif type(u)=="table" then
            theme.light=u.light==true theme.hiddenDock=u.hiddenDock==true
            for _,key in ipairs({"speed","glow","opacity"}) do apply(theme[key],u[key]) end
            if type(u.index)=="number" and themes[u.index] and type(u.enabled)=="boolean" then
                selectTheme(u.index,u.enabled)
            end
        end
    end
    -- Общий код передаёт только параметры из белого списка. Имена остаются локальными.
    local url="https://frost-configs-xrevives.softbolt33.chatgpt.site/v1/"
    local dbKey="frost.named.v1"
    local profiles={names={},values={},idx=0}
    FX.profiles=profiles
    local function trim(name) return tostring(name or ""):match("^%s*(.-)%s*$") end
    local function read(k)
        if not database or not database.read then return end
        local ok,value=pcall(database.read,k)
        if ok and type(value)=="table" then return value end
    end
    local function add(name,data)
        if not profiles.values[name] then profiles.names[#profiles.names+1]=name end
        profiles.values[name]=data
    end
    local function persist()
        return database and database.write and pcall(function()
            assert(database.write(dbKey,{names=profiles.names,values=profiles.values,selected=profiles.names[profiles.idx]})~=false)
            if database.flush then assert(database.flush()~=false) end
        end)
    end
    local function endNotice()
        if profiles.successAge then
            profiles.successAge=nil
            profiles.successFade.amount=0
            profiles.success.Visible=false
        end
    end
    local function note(msg)
        endNotice()
        profiles.message=msg
        msg=FX.tr(msg)
        if profiles.status and profiles.status.Text~=msg then profiles.status.Text=msg end
    end
    local function selectName(index)
        local a=profiles.names
        profiles.idx=#a==0 and 0 or 1+(index-1)%#a
        local name=a[profiles.idx]
        profiles.chosen=nil
        profiles.dirty,profiles.reveal=true,true
        profiles.name.Text=name or ""
        if d.status then d.status.Text=name or FX.tr("Profiles") end
        profiles.code.Text=""
        profiles.remove=nil
    end
    local P=profiles
    P.mode=1 P.slide=0 P.rows={} P.quick=false
    local function releaseFields()
        pcall(function() P.name:ReleaseFocus() end)
        pcall(function() P.code:ReleaseFocus() end)
    end
    local function changeMode(index)
        releaseFields()
        P.mode=index P.remove=nil P.reset=false P.chosen=nil
        P.library.Visible=index==1 P.public.Visible=index==2
        P.dirty=true
        note("")
    end
    -- ПКМ открывает только список: общие строки, прокрутка, Load и уведомление.
    local function picker(active)
        P.quick=active
        P.reveal=true
        changeMode(1)
        P.slide=0
        P.nav.Visible=not active
        P.name.Parent.Visible=not active
        P.save.Visible=not active
        P.defaults.Visible=not active
        P.manage.Visible=active
        P.panel.title.Text=FX.tr(active and "Config list" or "Configs")
        FX.wake=.44
    end
    function FX.openConfigs(f,quick)
        if f.panel.open and P.quick==quick then FX.show(f) return end
        picker(quick)
        if not f.panel.open then FX.show(f)
        else FX.front(f.panel) FX.layout(f.panel) end
    end
    function FX.buildProfiles(f)
        local g,t=f.details,f.tray
        P.panel=f.panel
        P.nav=box(t,"Tabs",xy(14,42),xy(250,30),6,edge,10,g,.66)
        P.pill=box(P.nav,"Page",xy(3,3),xy(122,24),7,accent,8,g,.96)
        P.first=label(P.nav,"Tab","Profiles",xy(3,0),xy(122,30),12,paper,true,center,g)
        P.second=label(P.nav,"Tab","Codes",xy(125,0),xy(122,30),12,dim,true,center,g)
        P.library=box(t,"Local",xy(0,0),ud(1,0,1,0),5)
        P.public=box(t,"Public",xy(0,0),ud(1,0,1,0),5)
        P.public.Visible=false
        P.name=FX.field(P.library,"Name","1–5",14,83,157,26,g)
        P.save=FX.button(P.library,"Save",178,83,86,g)
        P.current=label(P.library,"Count","",xy(14,115),xy(162,22),11,dim,true,left,g)
        P.defaults=label(P.library,"Defaults","Reset",xy(177,115),xy(85,22),11,dim,true,right,g)
        P.manage=FX.button(P.library,"Manage",149,43,115,g)
        P.manage.Visible=false
        P.empty=label(P.library,"Empty","No saved profiles",xy(14,144),xy(250,25),12,dim,true,center,g)
        local sc=Instance.new("ScrollingFrame")
        P.scroller=sc
        sc.Name="Saved" sc.BackgroundTransparency=1 sc.BorderSizePixel=0
        sc.Active=true sc.ClipsDescendants=true sc.ScrollBarThickness=0
        sc.Position=xy(14,140) sc.Size=xy(240,106) sc.ZIndex=7
        sc.CanvasSize=xy(0,0) sc.Parent=P.library
        P.rail=box(P.library,"Rail",xy(261,141),xy(3,103),8,edge,2,g)
        P.thumb=box(P.rail,"Scroll",xy(0,0),xy(3,22),9,accent,2,g)
        -- Повторное использование видимых строк и одной частично видимой.
        for i=1,8 do
            local row=box(sc,"Profile",xy(0,0),ud(1,0,0,32),8,edge,8,g,.89)
            local dot=box(row,"Swatch",xy(11,11),xy(10,10),9,accent,3,g,1,45)
            local title=label(row,"Text","",xy(28,0),ud(1,-64,1,0),12,paper,true,left,g)
            title.ZIndex=10
            pcall(function() title.TextTruncate=Enum.TextTruncate.AtEnd end)
            local remove=box(row,"Remove",ud(1,-29,.5,-10),xy(20,20),10)
            for _,r in ipairs({45,-45}) do box(remove,"Arm",xy(5,9),xy(10,2),11,dim,1,g,1,r) end
            local check=box(row,"Selected",ud(1,-29,.5,-10),xy(20,20),10)
            box(check,"Tick",xy(3,10),xy(6,2),11,paper,1,g,1,44)
            box(check,"Tick",xy(6,8),xy(11,2),11,paper,1,g,1,-45)
            local number=label(row,"Index","",xy(9,0),xy(23,32),10,dim,true,left,g)
            number.ZIndex=10
            P.rows[i]={root=row,dot=dot,text=title,remove=remove,check=check,number=number}
            row.Visible=false
        end
        label(P.public,"Hint","Public code",xy(14,82),xy(120,23),12,paper,true,left,g)
        label(P.public,"Length","1–5   A–Z, 0–9",xy(128,82),xy(136,23),11,dim,true,right,g)
        P.code=FX.field(P.public,"Code","Enter code",14,110,250,31,g)
        P.import=FX.button(P.public,"Import",14,151,121,g)
        P.share=FX.button(P.public,"Share",143,151,121,g)
        label(P.public,"Privacy","Anyone with the code can load it.",xy(10,181),xy(258,25),11,dim,false,center,g)
        P.footer=box(P.library,"Selection",xy(14,0),xy(250,26),10)
        P.footer.Visible=false
        P.picked=label(P.footer,"Chosen","",xy(1,0),xy(139,25),12,paper,true,left,g)
        pcall(function() P.picked.TextTruncate=Enum.TextTruncate.AtEnd end)
        P.load=FX.button(P.footer,"Load",146,0,104,g)
        -- Одно уведомление на всё время жизни меню. Занимает место кнопки Load.
        local fade=group(g,0)
        P.successFade=fade
        P.success=box(P.library,"Success",xy(14,0),xy(250,26),10,hex("35E2AB"),9,fade,.14)
        P.success.Visible=false
        P.seal=box(P.success,"Seal",xy(54,5),xy(16,16),11,hex("62F4C0"),8,fade)
        box(P.seal,"Tick",xy(3,8),xy(5,2),12,hex("102E24"),1,fade,1,44)
        box(P.seal,"Tick",xy(6,7),xy(8,2),12,hex("102E24"),1,fade,1,-45)
        P.successText=label(P.success,"Message","Load successfully",xy(77,0),xy(170,26),12,paper,true,left,fade)
        P.successText.ZIndex=11
        P.status=label(t,"Feedback","",xy(12,245),xy(254,26),11,dim,true,center,g)
        P.dirty=true
        local saved=read(dbKey)
        if saved and type(saved.names)=="table" and type(saved.values)=="table" then
            for _,name in ipairs(saved.names) do
                if type(name)=="string" and type(saved.values[name])=="table" then add(name,saved.values[name]) end
            end
        else
            for i=1,5 do
                local previous=read("frost.profiles.v1."..i)
                if previous then add("Legacy "..i,previous) end
            end
        end
        local pos=1
        if saved and saved.selected then
            for i,name in ipairs(profiles.names) do if name==saved.selected then pos=i break end end
        end
        -- Старые имена меняем только при известном коде и свободном месте.
        local migrate=false
        for i,k in ipairs(profiles.names) do
            local row=profiles.values[k]
            local code=type(row.sharedCode)=="string" and row.sharedCode:upper()
            if code and #code<=5 and code:match("^[A-Z0-9]+$") and not profiles.values[code] then
                profiles.names[i],profiles.values[k],profiles.values[code]=code,nil,row
                row.sharedCode=code migrate=true
            end
        end
        selectName(pos)
        if migrate then persist() end
    end
    function FX.clearFields()
        for _,p in ipairs(FX.windows) do if p.picker then p.picker.reset() end end
        for _,t in ipairs({profiles.name,profiles.code}) do pcall(function() t:ReleaseFocus() end) end
        endNotice()
        profiles.remove,profiles.reset,profiles.chosen=nil,false,nil
    end
    -- F3 дописывает параметры Combat. Без них экспорт остаётся в F2. Читаем и F1. Два старых цветовых поля сохраняются для совместимости. Полученные данные целиком проверяются до применения.
    local function transferBase(text)
        local legacy=text and text:sub(1,3)=="F1."
        local extended=text and text:sub(1,3)=="F3."
        if not text then
            for _,e in ipairs({FX.resolver}) do
                if e.value then extended=true end
                for _,q in ipairs(e.options) do if q.value~=q.initial then extended=true end end
            end
        end
        local out={extended and "F3" or "F2"}
        local input,i,migrated=nil,0,false
        if text then
            assert(type(text)=="string" and #text<=512 and (legacy or extended or text:sub(1,3)=="F2.") and not text:find("%.%.") and not text:find("%.$"))
            input={}
            for part in text:sub(4):gmatch("[^.]+") do
                assert(#part<=8 and part:match("^%d+$"))
                input[#input+1]=tonumber(part)
            end
        end
        local function value(v,low,high,step)
            i=i+1
            local bool=type(v)=="boolean"
            local n
            if input then n=input[i] else n=bool and (v and 1 or 0) or v end
            if bool then low,high=0,1 end
            assert(n and n>=low and n<=high and (n-low)%(step or 1)==0)
            out[#out+1]=string.format("%d",n)
            if bool then return n==1 end
            return n
        end
        local u={physics=2}
        u.index=value(theme.index,1,8)
        u.enabled=value(theme.value)
        u.light=value(theme.light)
        u.hiddenDock=value(theme.hiddenDock)
        for _,key in ipairs({"speed","glow","opacity"}) do
            local q=theme[key]
            u[key]=value(q.value,q.min,q.max,q.step)
        end
        local data={version=2,theme=u}
        -- Сохраняем длину F2. Для рогов переиспользуем три неактивных поля цветов переключателей.
        local horns=FX.horns
        local packed=horns.value and 1 or 0
        local custom=horns.value or horns.paint~=0
        for _,q in ipairs(horns.options) do
            custom=custom or q.value~=q.initial
            if q.min then
                packed=packed*(floor((q.max-q.min)/q.step)+1)+floor((q.value-q.min)/q.step)
            else packed=packed*2+(q.value and 1 or 0) end
        end
        local tag=16110742
        for _,entry in ipairs(FX.list) do
            local row={}
            if entry~=horns and entry~=FX.hud and not entry.gear and not entry.combat then
                row.enabled=value(entry.value)
                row.rgb=value(entry.paint,0,16777217)
                if not legacy then
                    local maxStyle=entry==FX.models and 3 or nil
                    local extra=maxStyle and entry.options[1].value>maxStyle
                    -- В F2 два устаревших цвета переключателя больше не используются.
                    -- Расширенные стили оставляют в основном поле совместимый базовый вид.
                    local on,off=entry.onColor,entry.offColor
                    if extra then
                        local style=entry.options[1].value
                        on,off=15789231,15400000+modelKeys[style]
                    end
                    if custom and entry==FX.perf then on,off=tag,packed end
                    if custom and entry==FX.hat then off=horns.paint end
                    if entry==FX.hat and not FX.accs.value then on=16320856 end
                    if entry==FX.trail then
                        local style=(FX.opt(entry,5) and 1 or 0)+(FX.opt(entry,6) and 2 or 0)
                        if style>0 then on=16320900+style end
                    end
                    -- Keep the F2 field count. Only marked legacy switch slots carry accessories.
                    local extraGear=entry.extra
                    if extraGear then
                        local v=extraGear.options
                        if extraGear.value or extraGear.paint~=0 or v[1].value~=100 or not v[2].value then
                            on=16237000+(v[1].value-70)/5*4+(extraGear.value and 1 or 0)+(v[2].value and 2 or 0)
                            off=extraGear.paint
                        end
                    end
                    row.on=value(on,0,16777217)
                    row.off=value(off,0,16777217)
                    if input and entry==FX.hat and row.on==16320856 then
                        u.accessories=false row.on=0
                    end
                    if input and extraGear and row.on>=16237000 and row.on<=16237051 then
                        local flags=row.on-16237000
                        data[extraGear.id]={enabled=flags%2==1,rgb=row.off,Size=70+floor(flags/4)*5,Glow=floor(flags/2)%2==1}
                        row.on,row.off=0,0
                    end
                end
                if legacy and entry==FX.models then
                    value(1,1,2) value(false)
                    for _,q in ipairs(entry.options) do row[q.name]=q.initial end
                else
                    for j,q in ipairs(entry.options) do
                        local limit=j==1 and entry==FX.models and 3
                        if entry==FX.trail and j>=5 then
                            -- No new fields in F1/F2. Unmarked codes retain the original solid trail.
                            local style=(row.on or 0)-16320900
                            if style<1 or style>3 then style=0 end
                            row[q.name]=(j==5 and style%2==1) or (j==6 and style>=2)
                            if j==6 and style>0 then row.on=0 end
                        elseif limit then
                            local main=value((modelKeys[q.value]-1)%limit+1,q.min,limit,1)
                            local extension=(row.off or 0)-15400000
                            local upper=modelKeys[#modelKeys]
                            if row.on==15789231 and extension>limit and extension<=upper and main==(extension-1)%limit+1 then
                                row[q.name]=extension row.on,row.off=0,0
                                if entry==FX.models and not modelSlots[extension] then
                                    -- Сохраняем остальные параметры старого кода. Модель выключаем.
                                    migrated=true
                                    row.enabled,row[q.name]=false,modelKeys[1]
                                    local j=#out
                                    out[j-4],out[j-2],out[j-1],out[j]="0","0","0","1"
                                end
                            else row[q.name]=main end
                        else row[q.name]=value(q.value,q.min,q.max,q.step) end
                    end
                end
                data[entry.id]=row
            end
        end
        -- Reuse three reserved F2 integers without changing the length of the schema.
        -- Older payloads have no placement marker and keep the original top-right layout.
        if not legacy then
            local marker=16320855
            value(false)
            local a=value(theme.hudPos,0,16777217)
            local tagHUD=value((theme.hudPos~=0 or theme.keysPos~=0) and marker or 0,0,16777217)
            local b=value(theme.keysPos,0,16777217)
            -- Keep the old style slot for existing profile codes. Split was number 2.
            value(2,1,4) value(100,50,180,5) value(100,0,200,5) value(85,10,150,5) value(true)
            if input then
                local base=#out-9
                if tagHUD==marker then
                    u.hudPos,u.keysPos=FX.readPlacement(a),FX.readPlacement(b)
                end
                local first,second=u.hudPos or 0,u.keysPos or 0
                local tagValue=(first~=0 or second~=0) and marker or 0
                for j,v in ipairs({"0",tostring(first),tostring(tagValue),tostring(second),"2","100","100","85","1"}) do
                    if out[base+j]~=v then out[base+j]=v migrated=true end
                end
                if data.trail.on==16320853 then data.trail.on,data.trail.off,data.halo.off=0,0,0 end
                if data.winter.on==16320854 then data.winter.on,data.winter.off,data.wings.off=0,0,0 end
            end
        end
        if input and not legacy and data.perf.on==tag then
            local n=data.perf.off
            local row={rgb=data.hat.off}
            for j=#horns.options,1,-1 do
                local q=horns.options[j]
                local radix=q.min and floor((q.max-q.min)/q.step)+1 or 2
                if q.min then row[q.name]=q.min+n%radix*q.step else row[q.name]=(n%2==1) end
                n=floor(n/radix)
            end
            if n<=1 then
                row.enabled=n==1
                data.horns=row
                data.perf.on,data.perf.off,data.hat.off=0,0,0
            end
        end
        if extended then
            for _,e in ipairs({FX.resolver}) do
                local row={enabled=value(e.value)}
                for _,q in ipairs(e.options) do
                    if q.min then row[q.name]=q.min+value(q.value-q.min,0,q.max-q.min,q.step)
                    else row[q.name]=value(q.value) end
                end
                data[e.id]=row
            end
        end
        if input then
            assert(i==#input)
            return data,migrated and table.concat(out,".") or text
        end
        return table.concat(out,".")
    end
    -- F4 stores the original public fields and the builder in one bounded numeric stream.
    local function transfer(text)
        local alphabet="0123456789ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz-_"
        if text and text:sub(1,3)~="F4." then
            local data,canonical=transferBase(text)
            if data.resolver then data.legacyResolver=true end
            return data,canonical
        end
        if not text then
            local base=transferBase()
            local changed=false
            for _,q in ipairs(extra) do if q.value~=q.initial and not (q==FX.resolver.rows[1] and q.value==4 and FX.resolver.value) then changed=true break end end
            if not changed and (not FX.resolver.value or FX.resolver.rows[1].value==4) then return base end
            local out={"F4."}
            local function push(n)
                repeat
                    local i=n%32+1
                    n=floor(n/32)
                    if n>0 then i=i+32 end
                    out[#out+1]=alphabet:sub(i,i)
                until n==0
            end
            for token in base:gmatch("%d+") do push(tonumber(token)) end
            for _,q in ipairs(extra) do
                if q.min then push(q.value-q.min) else push(q.value and 1 or 0) end
            end
            local code=table.concat(out)
            assert(#code<=512)
            return code
        end
        assert(#text<=512)
        local values,n,factor={},0,1
        for i=4,#text do
            local digit=assert(alphabet:find(text:sub(i,i),1,true))-1
            n=n+digit%32*factor
            if digit<32 then
                assert(factor==1 or digit~=0)
                values[#values+1]=n n=0 factor=1
            else
                factor=factor*32 assert(factor<=33554432)
            end
        end
        assert(factor==1 and (values[1]==2 or values[1]==3))
        local count=#values-#extra
        local fields={"F"..values[1]}
        for i=2,count do fields[i]=string.format("%d",values[i]) end
        local data=transferBase(table.concat(fields,"."))
        local builder={}
        for i,q in ipairs(extra) do
            local x=values[count+i]
            assert(x and x<=(q.min and q.max-q.min or 1))
            if q.min then
                assert(x%(q.step or 1)==0)
                builder[q.key]=q.min+x
            else builder[q.key]=x==1 end
        end
        data.builder=builder
        return data,text
    end

    FX.transfer=transfer
    local function key()
        return trim(profiles.code.Text):upper()
    end
    local function findName(name)
        for i,k in ipairs(profiles.names) do if k==name then return i end end
    end
    local function storeProfile(name,data)
        add(name,data)
        selectName(findName(name))
        return persist()
    end
    local function short(v)
        local count=0
        for i=1,#v do
            local b=v:byte(i)
            if b<128 or b>=192 then
                count=count+1
                if count>5 then return v:sub(1,i-1) end
            end
        end
        return v
    end
    local function nameOK(n)
        if n=="" or n:find("%c") or short(n)~=n then return false end
        return not utf8 or not utf8.len or utf8.len(n)~=nil
    end
    local function importProfile(code,body)
        local ok,data,canonical=pcall(transfer,body)
        if not ok then note("Invalid profile · "..code) return end
        local previous=snapshot()
        local applied=pcall(function()
            restore(data)
            if body:sub(1,3)~="F1." then assert(transfer()==canonical) end
        end)
        if not applied then
            pcall(restore,previous)
            note("Import failed · "..code)
            return
        end
        local value=snapshot()
        value.sharedCode=code
        local old=profiles.values[code]
        local backup
        if old and old.sharedCode~=code then
            local j=1
            repeat backup="L"..j j=j+1 until not profiles.values[backup]
            for i,k in ipairs(profiles.names) do
                if k==code then profiles.names[i]=backup break end
            end
            profiles.values[backup],profiles.values[code]=old,nil
        end
        local written=storeProfile(code,value)
        changeMode(1)
        note(not written and "Applied · session only" or backup and ("Local backup · "..backup) or "Applied + saved")
    end
    local function valid(code)
        if #code<1 or #code>5 or not code:match("^[A-Z0-9]+$") then
            note("1–5 characters · A–Z or 0–9")
            return false
        end
        return true
    end
    local function exchange(upload,code)
        if not valid(code) then return end
        profiles.code.Text=code
        local requestFn=http and http.request or client and client.request
        if not requestFn or not task or not task.spawn then note("HTTP unavailable") return end
        local req={Url=url..code,Method=upload and "POST" or "GET"}
        if upload then
            local ok,encoded=pcall(transfer)
            if not ok then note("Check settings") return end
            req.Body=encoded req.Headers={["Content-Type"]="text/plain"}
        else req.Headers={["Cache-Control"]="no-cache"} end
        note(upload and "Sharing…" or "Loading…")
        profiles.busy=true
        local function finish()
            local ok,r=pcall(requestFn,req)
            profiles.busy=false
            if dead then return end
            if not ok or type(r)~="table" then note("Connection failed") return end
            local status=tonumber(r.StatusCode or r.status_code or r.status)
            local body=r.Body or r.body
            if status==409 or body=="TAKEN" then note("Code taken") return end
            if status==404 then note("No public code · "..code) return end
            if status==429 then note("Try again later") return end
            if upload and (status==201 or status==200) and body=="SAVED" then
                note("Shared · "..code)
                return
            end
            if not upload and status==200 and type(body)=="string" then
                importProfile(code,trim(body))
                return
            end
            note("Request failed · "..tostring(status or "?"))
        end
        if not pcall(task.spawn,finish) then profiles.busy=false note("Connection failed") end
    end
    function FX.action(action,chosen)
        if profiles.busy then return end
        local n=chosen or trim(profiles.name.Text)
        profiles.chosen=nil
        local code=key()
        if action~="Delete" then profiles.remove=nil end
        if action=="Share" or action=="Import" then
            if code=="" and P.mode==1 then code=n:upper() end
            exchange(action=="Share",code)
            return
        end
        if action=="Reset" then restore(nil) note("Defaults applied") return end
        if action=="Load" and n=="" then
            if code~="" then exchange(false,code) return end
            n=profiles.names[profiles.idx] or ""
        end
        if not nameOK(n) and not (action~="Save" and profiles.values[n]) then
            note("Name · 1–5 characters") return
        end
        local index=findName(n)
        if action=="Save" then
            local data=snapshot()
            local prior=profiles.values[n]
            if prior and prior.sharedCode then data.sharedCode=prior.sharedCode end
            local ok=storeProfile(n,data)
            note(ok and "Saved locally" or "Saved for this session")
        elseif action=="Load" and not chosen and not index and #n<=5 and n:match("^[a-zA-Z0-9]+$") then
            exchange(false,n:upper())
        elseif not index then note("Profile not found")
        elseif action=="Load" then
            local data=profiles.values[n]
            -- Старые локальные профили могут содержать лишь одну группу параметров.
            local valid=false
            if type(data)=="table" then
                local style=data.theme
                valid=type(style)=="table" and themes[style.index]~=nil and type(style.enabled)=="boolean"
                for _,def in ipairs(FX.list) do
                    local row=data[def.id]
                    if type(row)=="table" then
                        if type(row.enabled)=="boolean" then valid=true break end
                        for _,opt in ipairs(def.options) do
                            local v=row[opt.name]
                            if type(v)=="boolean" and type(opt.value)=="boolean" or
                               type(v)=="number" and opt.min and v>=opt.min and v<=opt.max then valid=true break end
                        end
                    end
                    if valid then break end
                end
            end
            if not valid then note("Invalid profile") return end
            local before=snapshot()
            if not pcall(restore,data) then
                pcall(restore,before)
                note("Load failed") return
            end
            selectName(index)
            note("")
            if P.mode==1 and P.panel.open then
                P.successAge=0
                P.success.Visible=true
                P.successDay=nil
            end
        elseif action=="Delete" then
            if profiles.remove~=n then profiles.remove=n note("Click × again to confirm") return end
            local keep=profiles.idx
            if index<keep then keep=keep-1 end
            table.remove(profiles.names,index) profiles.values[n]=nil
            selectName(min(keep,#profiles.names))
            note(persist() and "Profile deleted" or "Deleted for this session")
        end
    end
    local function limit() return P.quick and 7 or 3 end
    local function listY() return P.quick and 77 or 140 end
    local function railH() return limit()*36-5 end
    local function count() return min(limit(),#P.names) end
    local function offset()
        return clamp(P.scroller.CanvasPosition.Y/zoom,0,max(0,(#P.names-limit())*36))
    end
    function FX.configHeight()
        if P.mode==2 then return 238 end
        return listY()+36+36*max(1,count())
    end
    function FX.moveProfiles(y)
        local travel=railH()-P.barHeight
        local scroll=max(0,(#P.names-limit())*36)
        if travel>0 then
            local a=clamp((y-listY()-1-P.barHeight*.5)/travel,0,1)
            P.scroller.CanvasPosition=Vector2.new(0,px(a*scroll))
        end
    end
    function FX.profileScroll(my)
        local p=P.panel
        FX.moveProfiles((my-p.freeY)/zoom/p.factor)
    end
    local function loadY()
        return FX.configHeight()-33
    end
    -- Появление и уход идут по времени, в том числе когда список не изменился.
    local function tickNotice(dt)
        local age=P.successAge+dt
        if age>=2.2 then endNotice() return end
        P.successAge=age
        local enter=smooth(min(1,age/.22))
        local leave=smooth(max(0,(age-1.84)/.36))
        P.successFade.amount=enter*(1-leave)
        local y=px(loadY()+5*(1-enter)-3*leave)
        if y~=P.successY or zoom~=P.successZoom or P.successAge==dt then
            P.success.Position=xy(px(14),y)
            P.successY,P.successZoom=y,zoom
        end
        if P.successDay~=FX.mode then
            P.successDay=FX.mode
            P.successText.TextColor3=FX.mode and hex("07593E") or hex("88FBD0")
            P.seal.BackgroundColor3=FX.mode and hex("25CB92") or hex("65F2BC")
            P.success.BackgroundColor3=FX.mode and hex("009D66") or hex("32DC9B")
        end
    end
    function FX.syncProfiles(dt)
        if P.successAge then tickNotice(dt) end
        -- Старое длинное имя доступно для Load и Delete без обрезания.
        local field=P.mode==1 and P.name or P.code
        local text=field.Text
        if text~=P.lastInput or P.lastField~=field then
            if (P.mode==2 or text~=P.names[P.idx]) and #text>5 then
                local cut=short(text)
                if cut~=text then field.Text=cut text=cut end
            end
            P.lastInput,P.lastField=text,field
        end
        local n=#P.names
        local s=move(P.slide,P.mode-1,dt/.14)
        local y=offset()
        local slide=s~=P.slide
        local dirty=P.dirty or P.displayed~=P.chosen or P.zoom~=zoom or P.n~=n or P.light~=FX.mode or P.page~=P.mode
        local tint=P.tint~=accent
        local active=P.hot
        if not (slide or dirty or tint or P.off~=y or P.over~=active or P.removing~=P.remove or P.ask~=P.reset or P.prevLoadHot~=P.loadHot) then return end
        if dirty or slide then
            P.slide=s
            P.pill.Position=xy(px(3+122*smooth(s)),px(3))
            P.first.TextColor3=P.mode==1 and FX.text or FX.muted
            P.second.TextColor3=P.mode==2 and FX.text or FX.muted
        end
        if dirty or tint or P.prevLoadHot~=P.loadHot then
            P.prevLoadHot=P.loadHot
            P.pill.BackgroundColor3=mix(card,accent,theme.light and .22 or .34)
            P.nav.BackgroundColor3=FX.track
            P.manage.BackgroundColor3=mix(card,accent,.30)
            P.save.BackgroundColor3=mix(card,accent,.47)
            P.load.BackgroundColor3=mix(card,accent,P.loadHot and .81 or .58)
            P.import.BackgroundColor3=mix(card,accent,.47)
            P.share.BackgroundColor3=FX.track
            P.thumb.BackgroundColor3=accent
        end
        if dirty then
            local rows=count()
            local tall=n>limit()
            P.panel.title.Text=FX.tr(P.quick and "Config list" or "Configs")
            P.current.Position=xy(px(14),px(P.quick and 45 or 115))
            P.empty.Position=xy(px(14),px(listY()+4))
            P.rail.Position=xy(px(261),px(listY()+1))
            P.rail.Size=xy(px(3),px(railH()))
            P.empty.Visible=n==0
            P.current.Text=FX.tr("Saved")..(n>0 and ("   "..n) or "")
            P.rail.Visible=tall
            P.scroller.Visible=rows>0
            P.scroller.Position=xy(px(14),px(listY()))
            P.scroller.Size=xy(px(tall and 239 or 250),px(max(0,36*rows-4)))
            P.scroller.CanvasSize=xy(0,px(max(0,36*n-4)))
            P.barHeight=max(16,round(railH()*limit()/max(limit(),n)))
            P.thumb.Size=xy(px(3),px(P.barHeight))
            P.displayed=P.chosen
            P.footer.Position=xy(px(14),px(loadY()))
            P.footer.Visible=P.mode==1 and P.chosen~=nil
            P.picked.Text=P.chosen or ""
            P.status.Visible=not P.footer.Visible
            P.status.Position=xy(px(12),px(FX.configHeight()-31))
            if P.reveal then
                local top=max(0,(P.idx-1)*36)
                y=clamp(y,max(0,top-36*(limit()-1)),top)
                P.reveal=false
            end
            y=clamp(y,0,max(0,(n-limit())*36))
            P.scroller.CanvasPosition=Vector2.new(0,px(y))
        end
        P.defaults.Text=FX.tr(P.reset and "Confirm?" or "Reset")
        P.defaults.TextColor3=P.reset and accent or FX.muted
        if n>limit() then P.thumb.Position=xy(0,px((railH()-P.barHeight)*y/((n-limit())*36))) end
        for i,row in ipairs(P.rows) do
            local index=floor(y/36)+i
            local name=P.names[index]
            row.root.Visible=name~=nil and i<=limit()+1
            if row.root.Visible then
                local value=P.values[name]
                local pal=type(value)=="table" and type(value.theme)=="table" and themes[value.theme.index] or nil
                local confirm=name==P.remove
                local selected=name==P.chosen
                local current=not P.chosen and index==P.idx
                row.root.Position=xy(0,px((index-1)*36))
                row.remove.Visible=not P.quick
                row.check.Visible=P.quick and (selected or current)
                row.number.Visible=P.quick
                if P.quick then
                    row.number.Text=string.format("%02d",index)
                    row.number.TextColor3=selected and FX.text or FX.muted
                end
                row.text.Position=xy(px(P.quick and 54 or 28),0)
                row.text.Size=ud(1,-px(P.quick and 92 or 64),1,0)
                row.dot.Position=xy(px(P.quick and 33 or 11),px(11))
                row.text.Text=confirm and FX.tr("Remove? Click × again") or name
                row.dot.BackgroundColor3=pal and pal.colors[1] or accent
                row.root.BackgroundColor3=confirm and mix(card,hex("FF3954"),.51) or
                    mix(mix(card,FX.track,.4),accent,selected and .46 or active==index and .19 or current and .13 or 0)
            end
        end
        P.page,P.zoom,P.light,P.n,P.tint,P.dirty=P.mode,zoom,FX.mode,n,accent,false
        P.off,P.over,P.removing,P.ask=y,active,P.remove,P.reset
    end
    function FX.profileClick(x,y,click,context)
        if P.busy or x<12 or x>266 then return end
        if context and not P.quick and P.mode==1 and y>=82 and y<=110 and x<=171 then
            picker(true) return
        end
        if y>=42 and y<72 then
            if P.quick then
                if click and x>=149 then picker(false) end
            elseif click then changeMode(x<139 and 1 or 2) end
            return
        end
        if P.mode==2 then
            if not click then return end
            if y>=109 and y<=142 then pcall(function() P.code:CaptureFocus() end) return end
            releaseFields()
            if y>=150 and y<=177 then
                if x<=136 then FX.action("Import") elseif x>=142 then FX.action("Share") end
            end
            return
        end
        if P.chosen and y>=loadY() and y<loadY()+25 and x>=160 and x<264 then
            P.loadHot=true
            if click then
                releaseFields()
                FX.action("Load",P.chosen)
            end
            return
        end
        if y>=listY() and y<listY()+36*count()-4 then
            if #P.names>limit() and x>=254 then
                if click then grab={profiles=true} FX.moveProfiles(y) end
                return
            end
            local off=y-listY()+offset()
            if off%36>=32 then return end
            local index=floor(off/36)+1
            local name=P.names[index]
            if not name then return end
            P.hot=index
            if click then
                releaseFields() P.reset=false
                if not P.quick and x>=(#P.names>limit() and 220 or 231) then
                    P.chosen=nil
                    if P.remove~=name then P.remove=name note("Confirm removal") return end
                    P.name.Text=name FX.action("Delete")
                else
                    -- Выделение не меняет ни активные эффекты, ни адрес сохранения.
                    P.remove=nil P.chosen=name
                    note("")
                end
            end
            return
        end
        if not click or P.quick then return end
        P.remove=nil
        if y>=82 and y<=110 and x<=171 then endNotice() P.chosen=nil pcall(function() P.name:CaptureFocus() end) return end
        releaseFields()
        if y>=82 and y<=110 and x>=177 then P.reset=false FX.action("Save")
        elseif y>=114 and y<=137 and x>=202 then
            P.chosen=nil
            if P.reset then P.reset=false FX.action("Reset")
            else P.reset=true note("Reset settings? Click again") end
        end
    end
end
FX.rowIcons={antiaim=26,resolver=27,autostop=28,wings=9,scope=10,hat=11,halo=12,trail=13,models=14,winter=15,perf=16,grenade=17,configs=18,horns=19,hud=20,visor=21,pouch=22,bands=23,accs=25}
-- 18px compass and focus mark
masks[26]=[[
00000000ff00000000
0000000ffff0000000
00000fff00fff00000
000fff000000fff000
00ff0000000000ff00
00f000000000000f00
0ff00000000fff0ff0
0f0000000ffff000f0
ff00000fffff0000ff
ff0000fffff00000ff
0f000ffff0000000f0
0ff0fff00000000ff0
00f000000000000f00
00ff0000000000ff00
000fff000000fff000
00000fff00fff00000
0000000ffff0000000
00000000ff00000000
]]
masks[27]=[[
000000000000000000
00fffff0000fffff00
0ffffff0000ffffff0
0ff000000000000ff0
0ff000000000000ff0
0ff0000ffff0000ff0
000000ffffff000000
00000ff0000ff00000
00000ff0ff0ff00000
00000ff0ff0ff00000
00000ff0000ff00000
000000ffffff000000
0ff0000ffff0000ff0
0ff000000000000ff0
0ff000000000000ff0
0ffffff0000ffffff0
00fffff0000fffff00
000000000000000000
]]
masks[28]=[[
0000ffffffffff0000
000ffffffffffff000
00fff00000000fff00
0fff0000000000fff0
fff000000000000fff
ff00000000000000ff
f0000000000000000f
f0000000000000000f
f000ffffffffff000f
f000ffffffffff000f
f0000000000000000f
f0000000000000000f
ff00000000000000ff
fff000000000000fff
0fff0000000000fff0
00fff00000000fff00
000ffffffffffff000
0000ffffffffff0000
]]
function FX.paintCard(f)
    local level=f.switch and f.switch.level or (f.expanded and 1 or 0)
    local a,h=smooth(level),smooth(f.hot)
    f.inkLevel=level
    local base=theme.light and paper or hex("314973")
    if f.def.accessory then base=card end
    f.frame.BackgroundColor3=mix(base,accentLight,.035+.22*h+.45*a)
    if f.glass then
        f.glass.amount=.065+.135*h+.057*a
        f.border.amount=.18+.24*h+.22*a
    end
    if f.contrast then f.contrast.Color=theme.light and paper or ink end
    if f.rim then f.rim.Color=mix(mix(FX.track,FX.text,.18+.18*h),accentLight,.9*a) end
    tint(f.glyph,mix(accentLight,FX.text,.11+.27*h))
end
local hotCard
-- Use the same movable inspector as other feature cards.
function FX.buildAccessories(f)
    local zones={
        {"Head",24,FX.hat,FX.halo,FX.horns},
        {"Face",21,FX.visor},
        {"Back",9,wings},
        {"Side",22,FX.pouch},
        {"Legs",23,FX.bands,FX.trail}
    }
    local selected=1
    f.gallery=true
    f.accHeight=103+(#zones[1]-2)*44
    local g=f.details
    for i,z in ipairs(zones) do
        local x=11+(i-1)*52
        local btn=box(f.tray,"Slot",xy(x,45),xy(48,44),5,card,10,g,.96)
        z.btn=btn
        z.rim=outline(btn,FX.track,.65,1,g)
        z.icon=makeIcon(btn,#icons+1,xy(15,5),FX.muted)
        z.icon.asset=z[2] z.icon.fade=g
        z.caption=label(btn,"SlotName",z[1],xy(0,24),xy(48,17),10,paper,true,center,g)
    end
    function f.animate(dt)
        local z=zones[selected]
        f.accHeight=103+(#z-2)*44
        for i,slot in ipairs(zones) do
            local chosen=i==selected
            local hot=f.over==slot
            if slot.tint~=accent or slot.base~=card or slot.chosen~=chosen or slot.hot~=hot or slot.day~=theme.light then
                slot.tint,slot.base,slot.chosen,slot.hot,slot.day=accent,card,chosen,hot,theme.light
                slot.btn.BackgroundColor3=mix(card,accent,chosen and .24 or hot and .13 or .025)
                if slot.rim then slot.rim.Color=chosen and accent or FX.track end
                slot.caption.TextColor3=(chosen or hot) and FX.text or FX.muted
                tint(slot.icon,chosen and (theme.light and mix(accent,ink,.38) or accentLight) or FX.muted)
            end
            for j=3,#slot do
                local c=slot[j].card
                if c then
                    if c.frame.Visible~=chosen then c.frame.Visible=chosen end
                    if chosen then
                        if c.slotZoom~=zoom or c.resized then
                            c.slotZoom=zoom c.resized=false
                            c.frame.Position=xy(px(11),px(99+(j-3)*44))
                            c.frame.Size=xy(px(256),px(HEADER))
                        end
                        animateControl(c.switch,dt)
                        local h=move(c.hot,f.over==c and 1 or c.expanded and .72 or 0,dt/.12)
                        if h~=c.hot or c.inkLevel~=c.switch.level or c.lastCard~=card then
                            c.hot=h c.lastCard=card FX.paintCard(c)
                        end
                        if c.arrow then
                            local a=move(c.level,c.expanded and 1 or 0,dt/.16)
                            if a~=c.level then c.level=a c.arrow.Rotation=90*smooth(a) end
                        end
                    end
                end
            end
        end
    end
    function f.hit(x,y,click,context)
        if x<11 or x>=267 then return end
        if y>=45 and y<89 then
            local index=1+floor((x-11)/52)
            if (x-11)%52>=48 then return end
            f.over=zones[index]
            if click or context then
                selected=index
                f.accHeight=103+(#zones[index]-2)*44
                FX.wake=.44
            end
            return
        end
        if y<99 or (y-99)%44>=HEADER then return end
        local d=zones[selected][3+floor((y-99)/44)]
        if not d or not d.card then return end
        f.over=d.card
        if context then
            FX.show(d.card)
        elseif click then
            setValue(d,not d.value)
            if d.value then setValue(FX.accs,true) end
        end
    end
end
-- Only the settings for the selected editor page are laid out and hit tested.
do
    function FX.syncAim(f,force)
        local d=f.def
        if not (force or d.layoutDirty or f.z~=zoom or f.lang~=FX.lang or f.tone~=theme.paint) then return end
        local layout=force or d.layoutDirty or f.z~=zoom or f.lang~=FX.lang
        f.z,f.lang,f.tone=zoom,FX.lang,theme.paint
        d.layoutDirty=false
        if not layout then return end
        local top=42
        local active=f.visibleRows or {}
        for j=#active,1,-1 do active[j]=nil end
        f.visibleRows=active f.rowY=top
        for _,c in ipairs(f.options) do c.row.Visible=false end
        local function add(i,q)
            local c=f.options[i]
            q=q or (d.rows and d.rows[i]) or d.options[i]
            c.def=q
            c.row.Position=xy(0,px(top+#active*ROW))
            c.row.Visible=true
            if c.readout then c.readout.Text=FX.format(q) end
            if c.bar then
                c.level=(q.value-q.min)/(q.max-q.min)
                c.bar.Size=ud(c.level,0,1,0) c.knob.Position=ud(c.level,px(-5),0,px(-3))
                c.bar.BackgroundColor3=accent c.track.BackgroundColor3=FX.track
            elseif not c.direct then
                c.level=q.value and 1 or 0
                c.track.BackgroundColor3=FX.switchTone(q,c.level)
                c.knob.BackgroundColor3=mix(theme.light and paper or dim,paper,c.level)
                c.knob.Position=xy(px(2+16*c.level),px(2)) c.lit.amount=c.level
            end
            active[#active+1]=c
        end
        local rows=d.rows or d.options
        for i=1,#rows do add(i,rows[i]) end
        f.aimHeight=top+ROW*#active+9
    end
end

local function buildCard(t,def,col)
    if def.id then collect={} end
    local f={def=def,column=col,expanded=false,level=0,hot=0,options={},height=HEADER}
    local parent=def.accessory and FX.accs.card
    local g=parent and parent.details or t.fade
    g.last=nil
    if not parent then
        f.glass=group(g,.065)
        f.border=group(g,.18)
    end
    -- Легкое скругление углов карточки.
    f.frame=box(parent and parent.tray or t.page,"Feature",xy(0,0),ud(0.5,-8,0,HEADER),4,card,5,f.glass or g,parent and .68 or 1)
    f.frame.ClipsDescendants=true
    if parent then f.frame.Visible=false end
    local head=box(f.frame,"Heading",xy(0,0),ud(1,0,1,0),5)
    f.rim=outline(f.frame,FX.track,parent and .48 or 1,1,f.border or g)
    f.glyph=makeIcon(head,#icons+1,xy(11,10),FX.muted)
    f.glyph.asset=FX.rowIcons[def.id] or 20
    f.glyph.fade=g
    f.title=label(head,"Title",def.name,xy(39,0),ud(1,-113,1,0),#def.name>11 and 12 or 13,paper,true,left,g)
    if not parent then
        pcall(function()
            local stroke=Instance.new("UIStroke")
            stroke.Name="Contrast"
            stroke.Thickness=1.1
            stroke.Color=ink
            bind(g,stroke,"Transparency",.48)
            stroke.Parent=f.title
            f.contrast=stroke
        end)
    end
    pcall(function() f.title.TextTruncate=Enum.TextTruncate.AtEnd end)
    if def.actions then
        def.status=label(head,"Status","Profiles",ud(0,109,0,0),ud(1,-141,0,HEADER),11,dim,true,right,g)
        pcall(function() def.status.TextTruncate=Enum.TextTruncate.AtEnd end)
    else f.switch=newSwitch(head,def,g) end
    FX.tray(f)
    if def==FX.accs then FX.buildAccessories(f) end
    if def==FX.accs or def.actions or (def.options and #def.options>0) then
        f.arrowBand=box(head,"Expand",ud(1,def.actions and -31 or -73,.5,-10),xy(20,20),5,nil,7,g)
        if def.actions then
            for i=0,2 do
                box(f.arrowBand,"Arm",xy(4,5+i*4),xy(2,2),6,dim,1,g)
                box(f.arrowBand,"Arm",xy(8,5+i*4),xy(8,2),6,dim,1,g)
            end
        else
            f.arrow=box(f.arrowBand,"Arrow",xy(4,4),xy(12,12),6)
            box(f.arrow,"Arm",xy(2,3),xy(7,2),6,dim,1,g,1,45)
            box(f.arrow,"Arm",xy(2,7),xy(7,2),6,dim,1,g,1,-45)
        end
        for j,d in ipairs(def==FX.grenade and {def.options[4],def.options[5]} or def.rows or def.options) do
            local row=box(f.tray,"Setting",xy(0,42+(j-1)*ROW),ud(1,0,0,ROW),5)
            local wide=d.kind~="slider"
            local inset=def==FX.hud and 137 or def.combat and 96 or 123
            local room=wide and (d.action or d.labels) and 116 or wide and 173 or inset-21
            local keyLabel=label(row,"Key",d.name=="Litvin" and "Model" or d.title or d.name,
                xy(14,0),ud(0,room,1,0),def.combat and 10 or wide and 12 or 11,paper,false,left,f.details)
            pcall(function() keyLabel.TextTruncate=Enum.TextTruncate.AtEnd end)
            if d.kind=="slider" then
                f.options[j]=newSlider(row,d,f.details,inset)
            elseif d.action or d.labels then
                local cell=box(row,"Action",ud(1,-140,.5,-10),xy(126,20),6,edge,7,f.details,.8)
                outline(cell,dim,.145,1,f.details)
                local text=label(cell,"Value",FX.format(d),xy(22,0),ud(1,-26,1,0),11,paper,true,center,f.details)
                for k=0,3 do
                    box(cell,"Arm",xy(8+6*(k%2),5+6*floor(k/2)),xy(4,4),8,dim,1,f.details)
                end
                f.options[j]={def=d,direct=true,readout=text,cell=cell}
                if d.labels and not def.combat and not d.cycle then FX.makeChoices(f,f.options[j]) end
            else
                f.options[j]=newSwitch(row,d,f.details)
            end
            if def.combat then f.options[j].row=row end
        end
    end
    if def.actions and FX.buildProfiles then FX.buildProfiles(f) end
    if def.id then
        for _,c in ipairs(f.options) do c.def.control=c end
        collect=nil def.card=f
    end
    return f
end
for i,t in ipairs(tabs) do
    t.cards={}
    t.fade=group(scene,i==current and 1 or 0)
    if #t.features>0 or t.theme then
        t.scroll=true
        local page=Instance.new("ScrollingFrame")
        page.Name=t.name.."Content"
        page.Position=xy(16,58)
        page.Size=ud(1,-32,1,-77)
        page.BackgroundTransparency=1
        page.BorderSizePixel=0
        page.ScrollBarThickness=0
        page.Active=true
        page.CanvasSize=xy(0,0)
        page.ClipsDescendants=true
        page.Visible=i==current
        page.ZIndex=5
        page.Parent=root
        t.page=page
        if t.theme then FX.pending[#FX.pending+1]=function() buildThemes(t) end end
        for j,d in ipairs(t.features) do
            local col=d.column or (1+(j-1)%2)
            if d.id then
                FX.pending[#FX.pending+1]={t,d,col,j}
            else t.cards[j]=buildCard(t,d,col) end
        end
    end
end
function FX.buildNext(wanted,any)
    -- Строим только карточки нужной вкладки: иначе при старте за кадр
    -- собирались сотни объектов и первые секунды fps проседал.
    -- wanted=false — только отложенные задачи (привязка GUI, панель тем, эффекты).
    -- Иначе ещё и карточки той вкладки, которая сейчас открыта.
    -- any=true — достраиваем карточки любой вкладки в фоне (меню закрыто).
    local pick
    for i=1,#FX.pending do
        local item=FX.pending[i]
        if type(item)=="function" or (wanted and item[1]==wanted) or (any and type(item)=="table") then pick=i break end
    end
    if not pick then return end
    local nextCard=table.remove(FX.pending,pick)
    if not nextCard then return end
    if type(nextCard)=="function" then
        nextCard()
        if zoom~=1 then reflow(true) end
        return
    end
    local page,d,col,index=nextCard[1],nextCard[2],nextCard[3],nextCard[4]
    page.cards[index]=buildCard(page,d,col)
    FX.restoreInk=true
    if zoom~=1 then reflow(true) end
    -- Раньше здесь стоял theme.changed=true: каждая собранная карточка тянула
    -- перекраску ВСЕХ карточек всех вкладок. Красим только новую.
    if page.cards[index] then FX.paintCard(page.cards[index]) end
end
-- Встроенная иллюстрация. Рисунок хранится в самом скрипте как ряды индексов цветов.
-- Только прозрачный контейнер. Вокруг персонажа видна сама панель.
local canvas=box(root,"Vista",xy(16,58),xy(1,1),4)
canvas.ClipsDescendants=true
local portrait=box(canvas,"Portrait",xy(0,0),xy(300,312),7)
local texture,loadPortrait
do
    -- Фурри-портрет выключен: ни строк растра, ни загрузки, ни лишних элементов.
    -- Вернуть картинку: FX.furry=true.
    if FX.furry~=true then
        portrait.Visible=false
        FX.art=group(scene,0)
    else
    local codes="ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789-_"
    local palette={hex("000000"),hex("15151A"),hex("26262A"),hex("39393E"),hex("51515A"),hex("6D6D75"),hex("8B8C96"),hex("A6A7AF"),hex("BFC0C9"),hex("CDD1E4"),hex("DCE0ED"),hex("ECECF1"),hex("FAFAFB"),hex("FCFCFD"),hex("CE7C73"),hex("D99188"),hex("E5ADA4"),hex("EEC1B9"),hex("F3D9D5"),hex("A5A9BD"),hex("BEC3D5")}
    local data=[[
g_g_Ar
g_g_Ar
g_g_Ar
g_g_Ar
g_g_Ar
g_g_Ar
g_g_Ar
g_g_Ar
g_g_Ar
g_g_Ar
g_g_Ar
g_g_Ar
g_g_Ar
g_g_Ar
g_g_Ar
g_g_Ar
g_g_Ar
g_ALNEg_Aa
g_AJNIg_AY
g_AJNDLANDg_AY
g_AINCLAHBJALANCg_AX
g_AINCIAEACAEAIALANCg_AW
g_AJNBTAEBDAEAHALANCg_AV
g_AJNBTAEAGAHAEADAGAKANCg_AU
g_AJNBIADAGAKAIAEADAGAKANCg_AT
gSNBA0NBIADAGALANAIAEADAGAKANCg_AS
gMNJAyNBJAEAFAKALBIAEACAGAKANCAzNIgU
gKNGLDNCAwNBJAEBIALANBIAEACAGAKANBAxNMgS
gKNDLAIAHAGDIAKALANCAtNBLAFADAIAKALANALAIADACAGALANBAtNPgS
gJNDLAHAEADAEEFAGAIALANCArNCGADAHAKBNCIADACAGAKANBAqNGLAKAIAHAIBHAIAKANCgR
gJNDIAEADAGAUAJBIAHAFAEBFATALANCApNCHADAHAJAKANCLAHAEACAGALANBAnNELAKAJAHAGAFCGBFAEAFAHALANBgQ
gJNCKAFADAGALANEKATAFAEBFAIALANBLAAoNBHADAHAKBMANCLAHADBHALANBAkNELAJAHAFDGAHBICGAEBIANBgQ
gJNCIAEAFAJALANGKAIAFADBFAIALANALAAnNBIAFAHAKAJALANDLAHADAEAHALANBAgNELAKAHAFAEBFAGAIAJAKANELAGADAFALANBgP
gJNCHAEAHAJAKALANHLAHAFADAEAGAJALCAlNBKAGBJBKAMANDLAHADAEAIALANBAdNELAKAGAEADBFAHAJALANIJAEBIANBgP
gJNBKAGAEATAJBLANIMAJAGAEADAEAHAKALBAkNBLAFBJBKALANELAHADAEAIANBAbNELAIAGAEADBFAIAKANLKAFADAHANCgO
gJNBJAEAFAIAJBLANKLAIAFADBGAJALCARNSLAFAEAJCLANFKAGACAEAJANBAYNELAJAGAEADBGAIAKANNLAHADAHANCgO
gINCIADAGAJBUAKAMANLLAHAEACAEAIALCAMNMLINALAFAEAJCKANGKAFADAFAJANBAWNEJAGADACADAGAUALANQJAFAHALANBgO
gINBLAHADAHAKAJAUAKANNLAIAGADAEAHAKALBAINHLCKAIBHBGIHAGADBIAJBLANHKAFACAFAKANBATNEJAGAEADAEAGAIALANSJAFAGALANBgO
gINBLAGAEAUAKAJBKANPKAHAEADAGAJAKALANAACNIKAICGAFAEBDNBBGAJBLANIJAFADAGALANBAQNELAIAFADAEAGAJALANUJAFBKANBgO
gINBKAFAEAJAKAJBKANQLAIAFADAFAIALANILAJAIAHAFAEFFAGAHLGADACAGAJBKANJUAFADAGALANBAONDKAIAFAEBGAIALANWJAEBJANBgO
gINBKAFAEAJAKAJCLANRKAGAEBHALANFKAHAGAFAEADAEAFAGAHAUAJAKALBNILCKAFADAGAJBKALANJIAEADAHALANBALNDLAIAGAEBGAIALANYKAEBKANBgO
gINBJAEAFAJAKAJCLANSLAHAEADAGAJANCJAHAFADBEAFAGATAJALBNPLBGADAGAJCLANKHADBIANBAJNEKAGAEADAFAHALANaKAEBKANBgO
gHNCIAEAGAJELANGLAKALANJLAIAFADAFAIANAIAFADAEAFAHAIAJEKALANPLAIAFAHAJAUAIAKANKLAHADAEAIALANAAHNCLAKAHAFADAEAGAJALANbKAEBKANBgO
gHNBLAHADAGAKAJDLANGKAJBKALANJJAGADAEAHAFACAEAHAJAKAJCUAJDLBNNLAKAIAJDKANLLAGADAFAIANBAENDLAIAFADAEAGAIALANdKAEBKANBgO
gHNBLAGADAHAKAJDLANGMALAJAUAKALANJKAGADCCBFAHAUAJIKALAMANMLAKBLCMANMLAGADAFAJANBABNDLAIAGADACAFAHAKANfKAEBKANBgO
gHNBLAGADAHAKAJDLANIMAKAIAJALANJLAHADACADAEACADAEAGAIAJIKALANMLBNRKAGADAFAKANFKAHAEADAEAHAKANALANfKAEBKANBgO
gHNBLAFADATAKAJDLANKKAUAJAKALANILAHAEAFAIAGAFADBEAGATAJHKALANgJAFADAGAKANCLAIAFADBGAIALANiKAEBKANBgO
gHNBKAFAEAIAKAJDLANLKAIAUAKALANILAIAUANALAJAIAGADACAEAHAJFUAJAKAMANgIAEADAHALANAKAGAEADAFAIALANkKAEBKANBgO
gHNBKAFBJAKAJDLANMKAJAIAJALANOKAIAFADBGAIAKAJFKALANfLAIAEBHATAFADAEAHAKANdLANHJAEBKANBgO
gHNBUAEAFAJFLANNLAJAIAJALANPKAHAEADAFATAJGKALANfLAHADBEADAGAIALANeLANHJAFBLANBgO
gHNBIAEAFAKAJELANOLAJAIAJALAMANOLAJAFADAEAGAJGKALANfIAEACAFAIALANfLAKANHKAFAGALANBgO
gHNBIAEAFAKAJELANPLAJAIAJAKALANPKAHAEADAFAIAKBJELANeKAGAHAKANgLAKBNHJAFAGALANAgP
gHNBIAEAFAKAJEKAMANPLAJAUBJAKALANOLAIAFADAEAHAJAKAJCUAJALANeLBNhLAJAKANHIAEAHANBgP
gHNBIADAFAKAJEKAMANQLAJAUBJAKALANPKAGADBGAUAKAJDLAtCLAJALANGLATADAHALANAgP
gHNBTADAFAJFKAMANRLAKAUAJBKALANPLAHAEACAFAIAKALAMALAMAtCKAJALANGLAHADAHANBgP
gHNBTADAFAJFKAMANSLAJAUBJAKALANPLAIAFAEAGALAtFLAJAKANHLAGADAHANBgP
gHNBTADAFAJFKALANTLAJAIBJAKANRLAHAIAtGLAIAKANHKAFADAHANBgP
gHNBTADAFAKAJEKALANULAJBIAJAKALAtZKAIAKANHKAFACAHANBgP
gHNBTAEAFAKAJFLANWKAJBKALAtZJAIAKANHKAFADATANBgP
gHNBTAEAFAKAJFLANXLAtbLAJAIALANHKAFAEAIANBgP
gHNBHAEAGAKAJFLAt0LAIAJALANHIAEAFAKANBgP
gHNBHAEAGAKAJFLAt0KAJBNIIADAFALANBgP
gGNCHAEAGAKAJFKAMAtyLAJAUAKANIHADAFAKANBgP
gGNCHAEAGAKAJFKAMAtyLAJAUALANIHADAFALANBgP
gGNCHAEAFAKAJFKALAtyKAUAJALANHLAHADAGALANAgQ
gGNCHADAFAKAJFKALAtxLAJAUAJALANHLAHADAHANBgQ
gHNBTADAFAKAJGLAtxLAJBKANILAGADAJANBgQ
gHNBIADAFAKAJGLAtxKAJBLANIKAEADAJANBgQ
gHNBIADAFAKAJGLAtwLAKAJBLANIKAEADAJANBgQ
gHNBIADAFAKAJGLAtwLAJAUAJALANIJADBJANBgQ
gHNBIADAFAKAJGLAtwLAJAUAKALANIUAEAFALANBgQ
gHNBIAEAFAKAJGKAtQLFNZKAUAJAKAMANHLAHADAGALANBgQ
gHNBIAEAFAKAJGKANVJAHBGBHAJALANuLAIAHAGBHBGCHAIALANVLAJAUAJALANILAFADAGALANBgQ
gHNBJAEAFAJHKANSLAIAGAFAEBDCEAGAIAJALANpLAIAFAEDFBEEFAHAJALANSLAJAUAJALANILAFADAGANCgQ
gHNBKAFAEAIAJGKAMANPLAIAGAECGAHCGAFAEBFAHALANnUAGAEADAFAGAHAIEHBFADAEAFAHAKANRKAJAUAJALANILAFADAHANCgQ
gHNBLAFAEATAKAJGLANOLAHADBFATAJALANCLAJAIAGAEADAHALANkLAIAEADAFAHAJANIKAIAGAEADAFAIANQKAJAUAJALANILAFAEAIANCgQ
gHNBLAGADAHAKAJGKANNJAGADBGAKANILAHAEBIANjLAHAEADAFAJANMLAIAFACAFAIANPKAUBKAMANIJAEBKANBgR
gHNBLAGADAHAKAJGKAMANLKAGADAEAHALANKLAGADAFALANhLAHADBGAKANPJAFACAEAJANOKAUBKAMANHMAIADAEAKANBgR
gHNBLAGADAHAKAJGKAMANKLAGADAEAIALANMKAFADAHANhIAEACAGALANRJAFACAFAJANNLAJBKANILAHACAFAKANBgR
gHNBMAHADAHAKAJGKAMANKHAEBIALANOTAEAFAKANfKAFADAGAKANSLAIAEACAGALANMLAJBLANILAHADAFALANBgR
gHNCIADAGAKAJHLANJJAFAEAHALANLKAJBKALAGADAHALANdLAHADAFAKANULAIAEBIANNKAJALANILAGADAGALANBgR
gINBJAEAFAJIKAMANHLAGADAHALANKLAIAFCGAIBEAFAKANdKAFADAIANILAJCLANILAGACAGALANMLAKANJLAFACAIANCgR
gINBKAFBJIKALANHHAEAFAJANKLAHAEACABACBFAIAGAEAIANdHADAGAKANHIAGAEADAEAGAIALANHIAEBJANYLAEACAIANBgS
gINBKAFAEAJAKAJHLAMANFKAFADAHALANKIAEABECAGAHAEAHANdFAEAIANGLAIAFACABCCAFAIALANGLAGADAHANYKAEADAIANBgS
gINBKAFAEAJJLANGHADAFAKANKLAFACABFEAGAEAHALANbKAEAFAKANGIAFACABECAEAIANHIAEAFALANXKAEAFAKANBgS
gINBKAFAEAJAKAJHKANFLAFADAHALANKIADABGCADAEAHALANbHAEAHALANFLAGACABGCAFAIANGKAFAEAJANXIADAFALANBgS
gINBLAGAEAIAKAJHKANEMAIAEBJANKLAGACABIDAHALANbIAGAJANGIAEABIDAGALANGHADAHANWLAGACAGALANBgS
gINBLAHAEAGAKAJHKAMANDLAGACAGALANKJAEABJCAGALANbLBNGLAHACABJEAJANGIAEAFAKANVLAGACAGALANAgT
gINCIADAFAJJLANDKAFADAHANLHADABJCAGALANkKAFACABJDAIANGKAFAEAKANVKAFADAIALANAgT
gINCIADAFAJJLANDIADAEAKANKLAFABKCAGALANkIADABKCAHALANFLAFAEAJANVJAEBJANBgT
gINCJAEAFAJJKALANCHACAGALANKKAEABKCAGALANjLAHADABKCAGALANFLAHADAHANVIAEAFAKANBgT
gHNDKAFAEAIAJJLANBLAFACAHANLJAEABKCAGALANjLAHACABLEAKANGIADAGALANUIAEAFALANBgT
gDNHLAHAEATAJKLAMAIAEBIANLJAEABKDAHALANjLAGACABLEAKANGJADAGALANUIAEAGALANBgT
A_NHLBKCGAEATAJJUAJAKAHADAFAKANLUAEABKFAIANkLAGACABLEAKANGKAFBKANUGAEAIANBgU
A7NHLAKAIAHAGBFCEAGAUAJJUBJAGADAGALANLIAEABJDAHALANkLAGACABLEAKANGLAGAFAKANTLAFAEAIANBgU
A5NELCJAIAHAFAEADCEAFCIAJKUAJAIAFACAHANMIAEABJDAIANlLAGACABLEAKANGLAHAEAJANTLAFAEAUANEgR
A5NBLAKAIAHAGBFADACADAEAFAHAIBJOUAJAUAFACAHANMIAEABJFAKANlLAHACABLEAKANHHAEAJANNLBKCLAJAEAFAJANKgL
A4NCIAECDBEAFAGAHAIAUAJQUAJAKAJAFADAHANMIAEABICAGALANmHADABLFAKANHHAEAJANMKAGAFFCADAGAHDJBKALANEgJ
A4NBLAFACAEAGAHBTAIAUAJSKBLAMAKAFAEAUANMJAEABIDAHANnIAEABKCAGALANHHAEAJANMKAGAEDDBCFDAEAFBGAHAIALANBgJ
A4NBLAFACAGAKBJBUAJAUAJOKBLAMBNBKAGAHALANMJAFABIEAJANnJAFABKDAHANHLAGAEAJANNKAIEHAGEFDDCEAGAKANBgI
A4NBLAHADAEAGAJAKAJAUAJQKALAMANAMBNAMALBNNLAGACABHFALANnLAGABKEAUANHLAGAEAJANXLEKAIAHAGADBHANBgI
A4NCKAGADBFAIAKAJSKBLBMBNRIAEABHFALANoIADABICAFALANHLAGAEAJANfIAEADAHANCgH
A5NCLAHAEACAFAIAJWKALCNPLAGACABFDAHANpLAFACABHDATANILAGAEAJANdLAIAFAEAGALANCgH
A5NDLAIAFADAEAHAJAKAJRUBJDLANPIAEACABDCAFAKANqIAEABHFAKANILAGAEAKANcLAHAEBGAKANCgI
A7NDKAGADBGAUAKAJXLANOLAIAGAEADACAEAGAJANrLAHADABFEAIANJKAFBKANbKAGAEADAGAKANDgI
A8NDLAHAEADAFATAKAJWLANQLAJAIBJALANtLAHAEACDEAIALANJJAEAFALANZLAIAFADAEAHALANCgK
A9NDLAIAFADAEAHAKBJTKALAtFLAIAGAFAGBIALANKKAFAGALANXLAJAGAEADAGAIANDgL
A-NDLAKAGADBGAJAKAJSLAtILAKALBNMLAIAJANXKAHAEADAEAHAKANCgN
gANDLAHAEACAGAIAJNRAQBRASALAtZMBNWLAIAFADBFAJALANCgO
gBNDLAIAFADAFATAJJSARAQBPBQASAMAtZMANVLAIAFADBFAHAKANCgQ
gCNDMAJAFADAEAIAJHIAQAPAODQASAMCLAMANeLAINN9KAGAEADAEAHAJALANCgR
gDNDMAKAGADAEAIAJFIAHAPAOAPAOCPASAMBSCLANdHADACLEAKAN8IADABAEAIALANCgT
gFNBMANAKAGADAGAJEUAHAGAOAPAQBPAOAQASCQAPAHASAMDNZHADABICAEAFAHANlLCMANTKAGADAEAUANCgU
gGNCLAHADAGAJEUAHCRCPAOAPARAQAPAOBHASAMDNZKAGACABFCAEAGAIALBNhMBLASARAQBRALAMANSKAGADAGALANAgV
gHNBLAGADAHAJFUAIBSBRAQAOAPAOCPAQASALAMDNaKAGADABCCAEAGAIALANkLASARAQAPAOBPASAMDNAMBNNKAFAEAHALANAgU
gHNBJAFAEAIAKAJISBQAOCPAQARASALAMENbKAHAFCHAIALANlLARAPAOEPASAMCSCMANOUAEBIANBgT
gHNBIAEAFAKAJKSARAQCSBMDNgLAKAJAKANnMAIAPAOBPAQAPAOAPASCRAQAPAQALANOLAGADAFAKANBgS
gGNBLAGADAGAJBUAJILBSCMBtQMAIAPBRASBQAOAPARASAQAPAOBQALANPJAFADAGALANAgS
gGNBKAEADAIAKAJAUAJILAMBtVLASBLAMASAQAOAPAQAPAOCQASAMANQIADAEAIANBgR
gGNAMAIADAFAJAKAJKKALBNCMAtWSAQAOEPARASAMANRLAGADAFALANBgQ
gGNALAGADAGAJOKBLCMAtVLARAPCQARASALAMCNRIAEADAIANBgQ
gFNBJAEADAHAKAJSLAtWLASARASBLAMENRLAHADAFAKANBgP
gFNBTADAEAIAJTKAMAN3KALANbMCNaJAEADAIANBgP
gFNALAGACAFAUAJUKALAN1LAGBKAN4LAHADAFALANAgP
gFNAKAEACAHAJWKALANkLAIAUALANLHAEAGALAN5JAFAEAIANAgP
gENBIAEBIAJXKALANiLAGAEBGAKANJKAFAEAIAN6LAHAEAGALANAgO
gENALAGACAGAJaKALANYKAJALANDLAHADDFAJANIIADAGALAN7JAFBKANAgO
gENAKAFADAHAJbKALANXIAEAGALANCIAEADAHAIAFADAFAUANGLAGADAHAN8LAGAEAIANAgO
gENAIAEBIAJcKALAMANVJAEBIALANALAGADAGANALAJAFADAFAIALANEIADAFAJAN8JAFAEAIANBgN
gENAHADAFAUAJdKALAMANULAHADAEAJAKAGADAFAJANCKAGADAEAGAJALANBLAGADAHALAN3LAJBUAHAFADAFAKANBgN
gDNALAFACAGAJMKBJRKALBMANSLAGACAEAGADAEAIANEKAHAEACAEAGAIAKAHADAEAKANxKAIAHAGDFAEBDBBAEAIANBgO
gDNALAFAEAHAJJUBIATBUAJSKALAMANSJAFADACADAHALANGIAFADBEAFADBHANpLBJAIBHAFCEADACBDCEDFAGAIALANBgO
gDNAIAEAFAIAKAJCICHAGAFCEADBEAGAIAUAICUAJNKALANSKAHAGAHALANILAIAGAFAEBGALANkLCKAIAGAFAEADCCBDAEAFDGAHAIBJBKALANCgP
gDNAHADBGAHBGAFAEADCCCDBBCCADDEBGAIAJMKALBNRLCNLLAKAJBLANjKAIAHAFAEBDACBDAEAFAHBIAUAKBLAKALBNIgQ
gCNBKAGADACCDBCBDAFAGCIAHADACAFBEACEDAEAGAIAJNKALAtFLAIAFADBCBEAFAGBIAJAKANQgS
gCNCKATAFAEBFAHAIBUAKALCMAKAEADAIAKAUAIDHAFADBFAHAIAJMKBLBMAN5LCKCJAIAHAEABACAFAHAIAJAKALBNHge
gDNDKDMANHLAFADAHAKBJBKCJAHAFADBFAGAIAUAJNKALCMANwKAIDHAGAFBECDCCBGALANIgi
gDNRHADAGAJAKAJEKBJATAFAEADAEAGATAUAJAKAJBUAJJKBLBMANsLAHAEADDECFEGAEABAFAKANCLBgm
gFNCAKNBJAEBIAJHKCTAGAEADBEAGAIAJPKBLBNrUAHDIBJALFIAEADAGALANBgp
gTNBLAGADAFAIAKAJIKAJAIAGAFAEADBGAJRKBLANpLCNALANGKAHAEADAGAKALAgr
gUNBKAGADAFAIAKAJJKAJAUAIAGAFAGAUAJGUAJHUAIAJBKANzJAGADAEAHALANAgs
gUNCJAFADAEAIAKAJOUAJHUAJGUAICUAJALANwLAHAFACAEAIALANBgs
gVNCKAGADAEAIAJOUBJDKEJIKBLANvLAIAFADBFAUANBgu
gWNCKAGACAFAIAJNUBJBKALAMELHNyJAGAEACAEAHALANBgv
gXNCKAFACAFAIAJNKBLAMAN-LAIAFACADAGAIANCgw
gYNCJAEACAGAJAKAJJKALAMAtBUAEABAFAHALANCgx
gZNCIAEADAGAJJKALAtDIADBHALANCgy
gYNCMALAHADBGAJFUAJAKALAtEKAFACAFAJANDgx
gXNBLAIAHAJAKAHADBGAJFKAMAtGIAFACAFAUANDgw
gWNBLAHAEBIAKBGAEAGAUAJCKALAMAtIJAFADAFAJANDgv
gVNBLAHAEADAGAJBKAJAIAUBJAKALBtLKAFACAFAJANDgu
gUNBKAGADBHAJHKALAtOJAFADAFAJANCgu
gTNBKAGACADAHAJGKALAMAtQJAFADAFAKANCgt
gSNBKAGACADAHAJHLBMAtBLAJAKBLANKKAFACAGALANBgt
gRNBKAGACAEATAJJKDLEN6KAUAIAJDLBNGLAIAFADAGALANBgs
gQNBLAGADAEAHAJSKBLAMAN3KAJHKALANGIAEADAHALANAgs
gQNALAHACADAHAKAJVKALAN1LAJAIDUBJBUAJAKALANFTAEBJANBgr
gPNBIAEADAHAKAJUUCJAKAN0KAGAEDFBGBHBIAJAKALBNCLAGADAHALANAgr
gPNALAGADAGAKAJZLAN0KAGAFAEEDDEAFBGCHAIALAIADAFAKANBgq
gPNAJAEAFAIALFKHJKKALAN2LAKBJBIAHBGCFADACBBACADAFAGAFADBIANDgo
gPNAIAEADAFAGNIAJIKAMAtBLAJAHAGAEACABBCBEBFAUANFgm
gONBKAHAEADNEAGAJHKAMAtFLAJATAGAFADBEAFAHAKANHgk
gONCLAJAIBTAHATBHFGBHAIAJGKALAtJLAJAHAFAEADAEAGAIALANHgi
gPNMLAKALBKBJFKALAMAtMLBIAFADACADAGAIALANHgg
gPNLKAGAFAIAKAJGKALAtQLAKAIAGADACADAFAIALANHge
gRNIKAGACAEAIAJGKALAtULAIAGADACBFAIAKALANGgc
gUNDMAJAFACAEAHAJGKALAtXLAUAGAEADBFAHAKANHga
gTNDLAUAFACAFAIAJGLAtcKAHAEADBFATAKALANGgY
gSNDLAIAEACAFAUAKAJFLAtfKAHAFADBFAHAJALANGgW
gRNETAEADAGAIAKAJEKALAtiLAIAGAEADAEAGAIALANGgU
gQNDLAHAEADAGAJAKAJEKALAtlLAIAGAFAEBFAHAJALANFgS
gPNDLAHADBHAKBJEKALAtpKATAFADBFAGAIALANEgR
gONDKAGADAEAHAKAJFKALAtsKAIAGAEADAEAGAIALANDgQ
gNNDJAFADAEAHAJFKALBtvLAJAGAEADAEAGAIALANDgO
gMNDJAFACAEAHAJAKAJDKALAMAtyLAJAGAEADAEAGAIALANCgN
gLNCMAJAFACAEATAJFKALANTMAthLAJAGAEACAEAGAKANDgL
gJNBMBLAUAFADAEATAKAJEKAMANRMALAKCLAN1LCMANnLAIAGADBFAIALANCgK
gINCMBUAFADAFAIAJDUAJAKAMANSLAJBUAJBLANzMAKAJBKALANoLAIAFADAEAHAKANCgJ
gINCLAIAEADAGAUAJFKALANTKAJEKANzLAJDKALAMANoKAHAEADAGAJANDgH
gHNCLAHAEADAGAJAKAJELBNTLAKAJFLANxLAKAJFKALBNnLAIAFADAFAIALANBgH
gGNCLAHAEADAGAJGLAMANTMAKAJGLANxKAJIKALAMANnJAFACAEAIANCgG
gGNAMALAHAEBGAJAKAJEKALANULAJHLANxKAJAUAJIKALANnJAFACAFAJANBgG
gFNBLAHADBHAJAKAJELANVLAKAJHLANxLAKAJKKBLANmJAFADAHALANBgF
gENBLAHADBGAJGKAMANVLAJILANyLAKAJLKALANlLAIADAEAJANBgF
gENBIAEADAGAJGKAMANVMAKAJILANzLAKAJMKALANkKAFADAHANBgF
gDNBIAFADAGAJAKAJEKALANWLAKAJILAN0LBJNKALAMANiHADAFALANBgE
gCNBJAFACAFAUAJFKALANXKAJJLAN2LAJBKAIAGATAJIKALAMANgIAEBKANBgE
gCNALAGACAEAIAJFKALANXLAJKLAN2MALAKBHAEAFAIAJAUAJHKALAMANeJAEBJANCgD
gBNBTAEBHAJFKALANXLAJLLAN4MALAUAFADAGAJLKALAMBNbKAFAEAJANCAcNBAk
gANBJAEADAHAJGLANWLAKAJMLAN6LAHADAEATAUAJLKBLAMANZJAEBJANBAbNBLANCAi
gANALAGADAGAJGKANVLAKAJBUBJKKAN7JAEABAEAGAIAJNKALAMANXIAEBKANBAaNCLAKALANAAi
A_NALAHADAFAIAKAJEKALANULAKAJAUDJKKAN7LAHACABADAFAHAJOKALAMANULAGADAGALANAAbNBJAGAFAIANBAh
A-NBUAEBTAKAJFLANULAKAJQKAN8IADABAEADAEAFAIAKBJMKBLBNRJAEADAIANBAaNBLAGACBHALANAAh
A-NAKAGADAGAJAKAJBUAJBKAMANSMALAJEIBJLKAN8KAFACAGAIAFADBGATAJAKBJMKALCMENILAGADAFAKANBAZNCTAEACBFAKANAAh
A9NBIAEBIAKAJCUAJAKALANSLAKAJAUAJBKAJAGAFAIAJKKAN9HADAFAKBTAFADBFAHAIAJAKCJMKILBNBLAHADAEAIANBAZNCIAEBGAFAEAIANAAh
A8NBLAGADAGAKBJDKALANRMALAKAJAUAJCKAJAFBIAJKKAN9UAEADAIANBKAHAFADACADAFAHAIAUBJVKBIAGADBHALANBAYNCIAFADAGALAGADAIANAAh
A8NBIAEBIAKAJELANRLAKAJGKAJAEBIAJKKAN9LAGACAGALANBLAKAIAGAEADBEBFAGBHAICJOIBGAEACAEAHALANBAYNCKAFACAFAKANAHAEAHANBAg
A7NBLAHACAGAKAJEKALANQLAKAJAUAJGHADAEAIAJKKAN9MAHADAFAJANELAJAHAGAFAEADACBDAEAFBGAHCIAUAJDUAIATAHAGAFAEACADAFAIALANCAXNCKAGACAEAIANBUAFAGALANAAg
A7NBLAGACAGAKAJELANPMALAKAJAUBJEIAGADABAEAIAJKKAMAN9JAEADAIANBAANELAKAUAHAGAFAEADACBDDEAFAGDFBDCCADAGAIALANCAYNCKAGACADAHALANBJAFBLANAAg
A7NBLAGACAGAKAJDKALANNLAKBJHUAHAEACBBAEAIAJKKAMAN9LAGACAGALANAADNFLBKAIAHAGBEFDCEDGAHAIALBNBAZNCLAGACAEAHALANCKAFBLANAAg
A7NBLAGACAGALAJDKALANLLAKBJIIAFADBGBDAEAIAJKKAMAN-IADAEAJANBAFNILAJAUBICHCIBJBKAMANDAZNCLAHADAEAHALANDLAGAFAJANBAf
A7NBLAGACAGALAJELANHMALBKAJDUAJEUAHAEADAEAHALAKAEBIAJKKAMAN-KAFADAIANBAHNYAaNCLATAEBHALANELAGAEAIANBAf
A7NBLAGACAGALAJFLBNDMALBKAJBUAJEKCIAFADAEAGAJALANAKAFAEAIAJKKAMAN_HADAGALANAAKNTAbNCLAHAEBHALANGHADAHANBADNBAZ
A7NCHADAFAKAJGKGJCUBJEKAJAGAEADAFAHAKANCKAFAEAIAJKKAtAJAEAFAKANAA5NCLAIAEBHALANHHADAGALANAABNFAX
A7NCJAFAEAIAKAJUKAJAHAFADAEAHAJANAABNBKAFAEAIAJKKAtALAGADAIANBA3NCLAHAEBHALANIHADAGALANAABNFAX
A7NCLAHADAFAJAKAJBUAJNKBJAHAFADBGAIALANAACNBKAFAEAIAJKKAtBHADAGAKANAA2NCKAGADAEAHALANJIAEAGAKANDKAIALANCAW
A8NCKAFADAFAHAJQUAHAFAEADAFAHAKAMANAADNBKAFAEAIAJKKAtBKAFAEAJANAA1NCKAGADAEAHALANKKAFBJANCLAGAEAHALANBAW
A8NCLAJAFADBFAGAIAJKIATAGAEADBEAHAJALANAAFNBKAFAEAIAJKKAtBLAGADAHALANAAzNCKAGACADAHALANLLAFAEAJANCIAEABAEAKANBAW
A-NCJAGAEADACADAFAGATAIEHAGAFAEADACADAEAGAJALANAAHNBKAFAEAIAJKKAtCIADAGALANAAyNCKAGACADAHALANMLAFAEAUANBLAGADABADAIANBAW
A_NCLAUAHAFAEADACADBEDDACADAEBGATAJALANAAJNBKAEBIAJKLAtCKAFAEAKANAAwNCLAIAFADAEAHALANNLAFAEAIANBKAFADAEADAHALANAAW
gANELAJAHAFAEADEFBGAIAKALANCAKNBKAEBIAJKLAtCLAHAEAIANBAtNDLAIAEADAFAIALANOLAFAEAIANBIADAFAHAEAFAKANBAV
gCNELBKAIEKALBNDAMNBKAFAEAIAJKLAtDTAEAGALANAAqNELAKAHAEADAGAJANQLAFAEAIANALAGADAHAJAFADAIANBAV
gDNQAONBKAFAEAIAJKLAtDKAFAEAJANAAnNGKAHAFADAEAGAKANRLAFAEAIANAKAEADAIANAIAEAHANBAV
gFNMAQNBKAFAEAIAJKLAtDLAGADAHANBAfNJKAJAIAHAFAEBFAIALANSLAFAEAIALAHADAFALANAJAEAFALANAAV
gfNFKAFAEAIAJKLAtEIADAGALANAAZNJLBKAIAHAGAFAECFAGAIALANULAFBJAKAEACAIANBLAFAEAKANAAV
gdNHJAEBIAJKLAtEJAEAFAKANAARNILBNALAKAUAIBGAFDECFAGAHAJALANWKAFBJAHADAFAJANBLAFAEAIANBAU
gaNGMALBIAFACAEAIAJKLAtELAGADAHANYLBIAGDFAEBDCEAFAGAHBIAKALANZIAEAFAIAEADAHANCLAFADAIANBAU
gYNFKAUAIAGAFAEADACABAEAIAJKLAtFHADAGALANRLCJAIAHAFAEADACADBFDGAHAIBJALANeHADAFBCAFAKANCLAGADAHANBAU
gVNFLAIAGAFAEADBCADAEBCAEAIAJKLAtFIAEADAGAIAKBNCLBKIJAHAGAFAEADDEAFAGAHAIAJBKBLANiHADBCADAIANEHADAGALANAAU
gTNFKAIAFADACBDAEAGBHAIBEBIAJJKALAtFKAEABACADAEAFAGAHBGAFAEJDACADAEAFAGAIBJAKALANpIADABACAHALANEIAEAGALANAAU
gTNDLAIAFADACADAFAGATAUBJBKAJAEBIAJJKALAtFKAEABAEAFADACADCCJDAFAGBHAJAKALANuHADABAFALANFIAEAFALANBAT
gSNDUAGAEADAEAGAIAUAJFKAJAEBIAJJKAtGLAFADAHAKAIATAGCHAIIJAKALCNwLAGACAFAIANGIAEAFALANBAT
gRNCLAIAFADAEAGAIAKBJGKAJAEBIAJJKAtHHADAGALANBLCN_LAGAEAIALANGIAEAFALANAAU
gQNCKAHAEADAGAUAKBJIKAJAFAEAIAJJLAtHHACAFALAtFKBLANHIAEAFALANAAU
gPNCKAGADBGAJAKAJKKAJAFAEAIAJJLAtHIADAEAKAtQIAEAFALANAAU
gONCKAGADAEAHAKBJNEBIAJJLAtHKAFADAIAtQIAEAFALANAAU
gNNCLAGADAEAHAJAKAJAUAJMEBIAJJLAtHLAFACAHAtQIAEAFALANAAU
gMNDIAEADAHAKAJQEBIAJJLANgMALAMANjLAGACAFALAtPHAEAGANBAU
gMNCKAFADAGAUAJREBIAJIKALANeLAKBJAKBLANiHADBIAtOLAGAEATANBAU
gLNCLAHADAEAIAJSEBIAJIKALANeLAKAJAUAJBKALBNgLAGACAGALAtNLAFAEAIANAAV
gLNCKAFADAHAJRKAHADAEAIAJIKALANbLANALAIBJGLANgIADAEAIAtNLAFAEAJANAAV
gLNCIADAFAUAJQKBFACAFAUAJIKAMANaLAHATAIAFBIAKAJFKALANeKAFADAHAtNJAFBLANAAV
gKNCLAFADAGAJRKAJAEADAHAJJKAMANaKADAFAIAEADATAKAJHLANeHADAFAKAtMIAEAHANBAV
gKNCIAEAFAUAJRKAUAEAFAUAJJKAMANaJADAFAJAGACAHAKAJILANdJAEADAIAtMHAEAHANBAV
gKNCHAEAGAJSKAHAEAGAJKKAMANaHAEAGAKAHACAFAKAJIKALANcLAGACAGALAtKKAFAEAJANBAV
gKNBLAGADAHAJSKAGAEAHAJKKAMANZLAGADAHAKATADAEAJKLANdIAEBUAtKJAEAFALANBAV
gJNCJAEBIAKAJSFADAHAJKKAMANZLAFAEAIAJAUAEADAHAKAJIKANdLAGADAHAtKHADAHANBAW
gJNCIAEAFAJTUAEBTAJKKAMANZJAEAFAIAJBGADAGAKAJJLANdTADAFALAtILAGADAIANBAW
gJNCIAEAHAJSKAIAEAFAIAJKKAMANYLAHADAGAUBJATADAEAJKKANdKAFAEAIAtIJAFAEAKANBAW
gINDHAEAHAJSKATADAGAUAJKKANZLAHADAHAUAJBUAEADAIAJBUAJGKALANcLAHADAHALAtHHADAGALANAAX
gINCLAGAEAHAJSKATADAGAUAJKKANZLAGAEAIAJCUAFACAGAKAJJKANdJAEAFAKAtGLAGADAIANBAX
gINCKAFBIAJSKAHADAGAJJUAJALANZLAFBUAJDGADAFAKBJIKAMANcLAGAEAIAtGJAEAFAKANAAY
gINCJAEAFAJAKAJRKAHADAGAUAJIUAJALANZJADAFAUAJDTAEADAUAKAJIKALANdIAEAGALAtELAGADAGANBAY
gINCJAEAFAJUGAEAHAJJUAJALANZHACAGAUAJDUAFADAHAKAJJLANdKAFAEAJAtEJAEBIANBAY
gINCIAEAFAJUGAFAUAKAJJKAMANZGADAHAJFGADAGAJKKAMANcLAHAEAHALAtCLAHADAGAKANAAZ
gINCIADAGAKAJTFBUAKAJJKANZLAFAEAIAJFIAEBIAKAJJLANdJAEAFAKAtCJAEADAIANBAZ
gINBMAHADAGAKAJTEAFAUAKAJJLANZLAFBUAJFUAFADAGAJKKANdLAFAEAIAtBLAGADAGALANBAZ
gINBLAHAEAGAKAJTEBUAKAJHUAJALANZJAFAGAJHHADAGAKAJKLANdIAEAGALAtAIAEADAIANBAa
gINBLAHAEAHAKAJTEBUAJIUAJALANZHAEAGAJHIAEAFAJLKANdKAEBIAN-MALAGACAGALANBAa
gINBLAHAEAHAKAJTEAFAUAJIUAJALANZGADAHAKAJGUAFADATAJKKANdLAGADAGALAN9MAIADAEAIANBAb
gINBLAHAEAHAKAJTEAFAUAJIUAJALANYLAFAEAIAJIGADAFAUAJJKALANdIAEAFAKAN9KAFACAGALANBAb
gINBLAHAEAGAKAJTEAFAUAJJKALANYJAEAFAKAJIUAFAEAIAJKLANdKAFADAHAN6LCGADAFAJANCAb
gINBMAIADAFAKAJTEAFAUAJJKALANYIADAFAKAJIKAGADAGAUAJJKAMANdHACAFALAN2LBKCHADBIALANBAc
gINCIADAFAKAJTEBUAJIUAKAMANYHADAGAKAJIKATADAFAIAJKLANdJAEBJANzLBKAJCKAIAFACAGALANCAc
gJNBUAEAFAJUEBUAJJLANYLAGAEAHAKAJKFADAHAJKKAMANcLAGADAGALANxLAKAJFGADAFAKANCAd
gJNBKAGAEAIAKAUAJQUAEAFAUAJJLANYKAFADAIAKAJJKAHADAFAUAJKLANdIADAEAKANtMALBKAJBUBJAKAJAGADAFAJANCAe
gKNBHAEAHAJAUAJQUAFBUAKAJILANYJAEBIAKAJJKAUAEADAHAJKKANdKAEADAIANpMBLAKBJGKAJAGADAEAIALANBAf
gKNBIAEAFAJTFBUAJIKAMANYIADAFAJAKAJKKAGADAFAJKKALANcLAGADAGANmLDKBJJGADAEAHALANBAg
gLNAKAFAEATAJSFBUAJIKANYMAHACAGAKAJLKAUAEADATAJKKANdIADAEAKANiMALAKAJFUAJFKAJAGADAEATALANBAh
gLNALAHADAFAUAJRGAFAUAJIKANYLAGACAHAKAJMKAGACAFAJKKALANcKAFADAHANLMANOMALAKFJMKBIAFADAFAIALANBAi
gLNBIAEBHAJRGAFAUAJIKANYMAGADATAKAJMKAIADBIAJKLANcLAGADAGALAKALBNDLCKDLAMANELAKBLAMANALAKAJRKAJAHAEADAFAJANCAj
gMNALAGACAFAIAKAJPFBUAKAJHKANYKAFAEAIAJPGACAFAJKKALANcIAEBIAKAJBKALBKAJHKBLDKAJCKBJTIAFADBGAJANCAk
gMNBJAEADAGAJQFBUAKAJHKANYIADAFAUAJOKATADBIAJKKANcLAGADAGAKBJOKAJaUAGAEACAEAIALANCAl
gNNALAHADAEAHAJPEAFAUAJILANYHADAFAJAKAJPFACAGAJLLANcIADAFAJpKAJAHAFADBGAIALANCAm
gNNBLAGACAEAIAJNUAEAFAUAJHKAMANXMAGADAGAKBJOKATADAEAIAKAJJKAMANbKAFADAHAKAJnIAFADBFAIALANDAn
gONAMAKAFACAFAIAJMUAEAFAUAJHKANYKAFADAHAKAJQUAFACAGAKAJKLANcHADAGAKBJiKAJAUAGAEACAEAGAJANDAp
gONBMAIAEACAFAUAKAJKIAEAFAUAJHKANYKAEADATAKAJRTADAEAIAKAJJKANcJAFAEAIAKAJjHAFADAEAGAUALAMANBAr
gQNALAIAEADAGAJAKAJIKATADAFAUAJHKANYJAEADAIAKAJSFADAGAKAJKLANbLAGADAHAKAJfKAJATAFAEADAFAIALANCAt
gRNALAIAEADAFAUAKAJIGADAGAJIKANYJAEBUAJTIAEADAIAKAJBUAJGKANcIAEAFAJeKBIAGAEADAEAHALANCAv
gSNALAIAEACAEATAJAKAJGFADAHAJIKANYJAEAFAJAKAJTGADAFAUAJJKALANbKAFAEAHAJbKBUAGAEADAFAHAKAMANCAw
gTNALAIAFADAEAGAJAKAJFFAEATAJIKANYJAEAFAJVIAEADAHAJKLANcHADAGAJAKAJYKAJAHAFADAEAGAUALANCAy
gUNBKAGADBFAHAJCUAJBFAEAIAJHUAKANYJAEAFAJWHADAFAUAJJKALANbJAEBIAKAJVKAJAIAHAFADBFAIALANCA0
gVNBLATAFADBFAHAIAJAKAJAFAEAIAJHUALANYJAEAFAJWUAFADAGAJKKANbLAGADAGAJSKAJBIAHAFAEACADAFAHAKAMANBA2
gWNBMAJAHAEADBEAGAIBFAEAIAJILANYJAEAFAJWKATAEBIAJKLANbIAEAFAIAKAJNUATAHBGAEBDCFAHAJALANBA4
gXNCLAJAGAEACBEBDAEAIAJILANYUAEAFAKAJVKBGADAGAJKKAMANaLAGADAGAJGKAJAUCTAGBFAEADCCAEAFAHAUAKALAMAA7
gZNCLAIAHAFAEADACAFAJJLANYIADAFAKBJVKAIAEADAHAJKKAMANaIADAEAIAJBUATCHAGAFBEBDACBDAEAFAGAHAIAKALANAA-
gcNBMAKAUAHAFAGAJIKALANYIADAEAIAJAIAUEJRGADAEAIAJKKAMANZKAEACAFAGBFAEADGFAGBHAIAJAKALANBgB
gfNAMAJAFAGAJIKAMANYTACABAEAFFGAHAIMTAGCFACABAFAJAKAJJKAMANYLAFABACADAEEGAICUAKALCNCgE
gfNBUAEAGAJIKAMANYHACBDEEADBENFAEBDAEBDBGAKAJKLANYLAHADACAFAHAUAJBKALANBMANEgH
gfNAMAIAEAGAJILANZGACAEAIAJEIAHAGAFLGBHBIBKAHADAEAIAJKKAMANYJAEADAHALANHgM
gfNAMAIAEAGAJILANZGABAGALANGLONELAGACAFAUAJKLANYLAGADAGALANDgQ
gfNAMAIADAGAJILANZGABAGANcJAFACAGAJKKALANYIADAFAKANBgS
gfNAMAIADAGAJILANZGABAGANBAXNCMAIAEBHAJKKALANXKAEADAIANBgS
gfNAMATADAGAJILANYKAFADAIANAAaNBLAHADBHAKAUAJIKALANWLAFACAHANBgS
gfNAMATADAGAJILANYIADAEAJANAAaNBMALAHADAEAIAKAJHUAJAKALANWHACAFALANAgS
gfNAMATADAHAJILANYHADAFALANAAbNCLAGADAEAIAKAJKKAMANUIADAFAKANAgS
gfNAMAHADAHAKAJHLANXLAGACAGANBAcNCKAGADAEAIAJIUAJBKAMANTJAEAFAKANBgR
gfNAMAHADAHAKAJHLANXKAFACAHANAAdNDLAGADAFAIAKAJKKAMANSJAEAFAKANBgR
gfNALAHADAHAJILANXIADAEAJANAAfNCKAGADAEAIAKAJKKAMANRTADAFAKANAgS
gfNALAGADAHAKAJGKAMANXHACAGALANAAgNCKAGADAEAHAJLKALANPLAGACAGALANAgS
gfNALAGADAHAKAJGKAMANWLAFADATANBAhNCKAGADBGAKCJHUAJALBNNKAEADAIANAgT
gfNALAGADAHAJHKAMANWJAEBKANBAiNCLAHADBFAIAJAKAJJKALAMANLHADAFAJANAgT
gfNALAGADAHAJHKAMANVLAHADAGALANAAkNCLAIAFADBFATAJAKCJEUAJBKALANJKAFACAHALAgU
gfNALAGAEAHAJHKAMANVKAFAEAIANBAmNBLAJAHAEADBEAGAHAUAJBKCJEKALBNFLAHAEAFAJANAgU
gfNALAGAEAHAJHKAMANVJAEAFALANBAnNCMAJAHAFADACBEAFAGATAIAJIKCLCHAEBIANAgV
gfNALAGADAHAJAUBJEKAMANULAGADAHANCAoNELAIAGAEADACBDAEAFAGAHATAIBUAJBKCJAIAGADBHALANAgV
gfNALAGADAHAJILANUIAEAFAJANBAqNEMALAKAUAHAFAEBDBCADAEAFBGAHAICGAEACAEAHALAgX
geNBLAGADAHAJILANTLAGADAHALANBArNGMALBJAIATAGAFAEADACADBEAFCEADAFAIALAgY
geNBLAGADAHAJIKAMANSIAEAFAKANBAuNDMANFMALAKAHIIALANAgZ
geNBLAHADAGAJBUAJGLANRKAFADAHANBAzNUga
geNBMATAEAGAJBUAJGKAMANPLAHADAFAKANAA4NPgb
gfNBIAFAGAJBUAJHKALANOJAEADAIANBA8NJgd
gfNBKAFBIAJAUAJHUAKALANMLAGACAGALANAg_Al
gfNBLAGAEAHAJJUAJAKALINCLAHADAFAJANAg_Am
ggNBTAEAFAIAKBJGUAJAUAJHKALANALAHADBIANBg_Am
ggNBLAGADAFAUAKBJAUAJOKALAIAGADBHALANAg_An
ggNCUAFADAEAFAGAHAIAJNUATAGAEACAEAHALANAg_Ao
ghNCJAFADACCEAGAHBIFUAJAIAHAGAFADACADAGAJALANAg_Ap
ghNDKAIAHAGAEADBCADAEBFFEACADBEAGAUALANCg_Ap
gjNDLBKAIAGAFAEADHEAFAGAIALAMANCg_Ar
glNFMANALAJAIGKAMANDg_Au
goNRg_Aw
]]
    local lut={}
    for i=1,#codes do lut[codes:byte(i)]=i-1 end
    -- Читаем пары «цвет, длина» прямо из строки, без матрицы из 93 600 пикселей.
    local art=group(scene,0) FX.art=art
    portrait.Visible=false
    -- The ripples are behind the character and move with its container, including during resize.
    for j=1,3 do
        local w=.50-j*.08
        local seal=box(portrait,"LakeShadow",ud(.474-w/2,0,.976+j*.004,0),ud(w,0,.030-j*.005,0),
            6,hex("111939"),8,art,.09+.025*j)
        pcall(function()
            local g=Instance.new("UIGradient")
            local pt=NumberSequenceKeypoint.new
            g.Transparency=NumberSequence.new({pt(0,1),pt(.33,0),pt(.67,0),pt(1,1)})
            g.Parent=seal
        end)
    end
    for _,v in ipairs({{.20,.975,.109},{.259,.991,.107},{.608,.954,.122},{.69,.975,.067}}) do
        box(portrait,"Ice",ud(v[1],0,v[2],0),ud(v[3],0,0,1),6,paper,1,art,.62)
    end
    local nextLine=data:gmatch("[^\r\n]+")
    local y,mode,pendingLine=0,nil,nil
    local bytes,packed,im={},{},nil
    local function releaseTexture()
        if im then pcall(function() im:Destroy() end) im=nil end
        if texture then pcall(function() texture:Destroy() end) texture=nil end
    end
    local function native()
        if not (Content and Content.fromObject and buffer and buffer.fromstring) then return false end
        texture=game:GetService("AssetService"):CreateEditableImage({Size=Vector2.new(300,312)})
        if not texture then return false end
        im=Instance.new("ImageLabel")
        im.Name="Artwork"
        im.Active=false
        im.BackgroundTransparency=1
        im.BorderSizePixel=0
        im.ImageTransparency=1
        im.ImageColor3=rgb(255,255,255)
        im.Size=ud(1,0,1,0)
        im.ZIndex=8
        im.ImageContent=Content.fromObject(texture)
        packed[0]=string.char(0,0,0,0)
        for i=2,#palette do
            local c=palette[i]
            packed[i-1]=string.char(round(c.R*255),round(c.G*255),round(c.B*255),255)
        end
        return true
    end
    local grid
    local stopLimit=0
    local function probe(trial,count)
        local points={}
        for i=1,count do points[i]=ColorSequenceKeypoint.new((i-1)/(count-1),i%2==1 and ink or paper) end
        trial.Color=ColorSequence.new(points)
        -- Мало присвоить: часть клиентов молча выбрасывает длинную последовательность.
        return #trial.Color.Keypoints==count
    end
    local function fallback()
        releaseTexture()
        bytes={}
        y=0
        nextLine=data:gmatch("[^\r\n]+")
        local ok,trial=pcall(Instance.new,"UIGradient")
        if ok and trial then
            for _,limit in ipairs({16,12,10,8,6,4}) do
                local okGood,good=pcall(probe,trial,limit)
                if okGood and good then stopLimit=limit break end
            end
            pcall(function() trial:Destroy() end)
        end
        mode=stopLimit>0 and "gradient" or "solid"
        -- Одна сетка для всей иллюстрации. Позиции её строк задаются только один раз.
        FX.raster=true
        grid=box(portrait,"Raster",xy(0,0),ud(1,0,1,0),8)
    end
    -- Растр выкладываем по целым пикселям: соседние строки получают общую границу,
    -- поэтому при любом растяжении окна между ними нет щелей-полосок.
    local rasterRows={}
    local rasterCX,rasterCY=1,1
    -- Если клиент не даёт градиент, все следующие полосы рисуем прямоугольниками.
    local gradQuiet,gradFails=false,0
    FX.rasterRows=rasterRows
    local function placeRow(r)
        local o=r.o
        local x0=floor(r.x*rasterCX+.5) local x1=floor((r.x+r.w)*rasterCX+.5)
        local y0=floor(r.y*rasterCY+.5) local y1=floor((r.y+r.h)*rasterCY+.5)
        o.Position=ud(0,x0,0,y0)
        o.Size=ud(0,max(1,x1-x0),0,max(1,y1-y0))
    end
    function FX.rasterScale(cx,cy)
        if cx~=rasterCX or cy~=rasterCY then
            rasterCX,rasterCY=cx,cy
            if FX.rasterAt==nil then FX.rasterAt=1 end
        end
    end
    -- Пересчёт идёт порциями: полная перекладка тысяч строк за кадр — это фриз.
    function FX.rasterStep(budget)
        local at=FX.rasterAt
        if not at then return end
        local n=#rasterRows
        if at>n then FX.rasterAt=nil return end
        local stop=min(n,at+(budget or 480)-1)
        for i=at,stop do
            local r=rasterRows[i]
            if r.o and r.o.Parent then placeRow(r) end
        end
        FX.rasterAt=stop<n and stop+1 or nil
    end
    local function segment(x,row,w,h,c)
        local o=box(grid,"PixelRow",xy(0,0),xy(1,1),8,c,0,art)
        local r={o=o,x=x,y=row,w=w,h=h}
        rasterRows[#rasterRows+1]=r
        placeRow(r)
        return o
    end
    local function makeRow(line)
        if mode=="solid" and y%2==1 then return end
        local x,start,prev,n=0,0,0,0
        local pos,cols={},{}
        local function solidRuns()
            for j=1,n do
                local from=pos[j]
                local to=j<n and pos[j+1] or x
                if to>from then segment(from,y,to-from,1,cols[j]) end
            end
        end
        local function flush()
            if n==0 then return end
            local w=x-start
            if n<=2 and cols[1]==cols[n] then
                segment(start,y,w,1,cols[1])
            elseif gradQuiet then
                solidRuns()
            else
                local points={}
                for j=1,n do
                    local u=j==1 and 0 or j==n and 1 or (pos[j]-start+.5)/w
                    points[j]=ColorSequenceKeypoint.new(u,cols[j])
                end
                local strip=segment(start,y,w,1,cols[1])
                -- Проверяем, что градиент реально применился: иначе полоса осталась бы
                -- белой, и низ картинки превращался бы в белое пятно.
                local ok=pcall(function()
                    local grad=Instance.new("UIGradient")
                    grad.Color=ColorSequence.new(points)
                    grad.Rotation=0
                    grad.Parent=strip
                    if #grad.Color.Keypoints~=n then error("gradient dropped") end
                end)
                if ok then
                    gradFails=0
                else
                    pcall(function() strip:Destroy() end)
                    gradFails=gradFails+1
                    if gradFails>=6 then gradQuiet=true end
                    solidRuns()
                end
            end
            n=0
        end
        for i=1,#line,2 do
            local v=lut[line:byte(i)]
            local k=v%32
            local len=1+lut[line:byte(i+1)]+(v>=32 and 64 or 0)
            if mode=="image" then
                bytes[#bytes+1]=string.rep(packed[k],len)
            elseif mode=="solid" then
                -- Плотная отрисовка: два ряда на блок, но полная палитра —
                -- иначе светлые участки (лапы) схлопываются в белые полосы.
                if k~=prev then
                    if prev>0 then segment(start,y,x-start,2,palette[prev+1]) end
                    start,prev=x,k
                end
            else
                if k==0 or n>stopLimit-2 then flush() end
                if k~=0 then
                    if n==0 then start=x end
                    n=n+1
                    pos[n],cols[n]=x,palette[k+1]
                    if len>1 then
                        n=n+1
                        pos[n],cols[n]=x+len-1,palette[k+1]
                    end
                end
            end
            x=x+len
        end
        if mode=="gradient" then flush()
        elseif mode=="solid" and prev>0 then segment(start,y,x-start,2,palette[prev+1]) end
    end
    local function uploadRows(first)
        local pixels=buffer.fromstring(table.concat(bytes))
        texture:WritePixelsBuffer(Vector2.new(0,first),Vector2.new(300,y-first),pixels)
        bytes={}
        if y==312 then
            im.Parent=portrait
            bind(art,im,"ImageTransparency")
        end
    end
    -- Одноразовая загрузка. Ограничены и строки, и суммарный объём работы за кадр.
    loadPortrait=function()
        if not mode then
            local ok,ready=pcall(native)
            if ok and ready then mode="image" else fallback() end
            return
        end
        if y<312 then
            local first,work=y,0
            local rows=mode=="image" and 18 or 8
            local tries=0
            for i=1,min(rows,312-y) do
                local line=pendingLine or nextLine()
                pendingLine=nil
                local before=#rasterRows
                if pcall(makeRow,line) then
                    tries=0
                    y=y+1
                else
                    -- Клиент упёрся в лимит элементов: убираем недорисованную строку целиком
                    -- и повторяем её в следующем кадре, иначе остаются белые обрубки.
                    for k=#rasterRows,before+1,-1 do
                        local r=rasterRows[k]
                        if r and r.o then pcall(function() r.o:Destroy() end) end
                        rasterRows[k]=nil
                    end
                    tries=tries+1
                    if tries<4 then pendingLine=line break end
                    tries=0
                    y=y+1
                end
                work=work+#line
                if work>=(mode=="image" and 1400 or 900) then break end
            end
            if mode=="image" and not pcall(uploadRows,first) then fallback() end
            return
        end
        art.amount=.57
        portrait.Visible=true
        FX.alignPortrait=true FX.wake=.25
        loadPortrait=nil
    end
    end
end
local function paletteFrame(f)
    local index=f.value and f.index or 1
    local p=themes[index]
    local power=f.value and f.glow.value/100 or 0.6
    local c=p.period and sample(p,f.phase) or p.colors[1]
    local b=p.period and sample(p,f.phase+0.32) or p.colors[2]
    local glow=(p.period and .086 or .056)*power
    if f.light then
        local ground=hex("F9F9FF")
        local dark=hex("10192B")
        return {surface=mix(ground,c,.018+.035*power),frame=mix(ground,c,.50),dockEdge=mix(ground,b,.56),
         dock=mix(ground,b,.052),tile=mix(ground,dark,.066),main=mix(c,dark,.16),
         light=mix(c,dark,.49),secondary=b,speed=mix(c,b,.35),name=mix(c,dark,.55)}
    end
    local surface=mix(p.base,c,glow)
    local light=mix(c,paper,.29)
    local edgeColor=mix(mix(p.base,paper,.21),c,.18+power*.39)
    local rail=mix(mix(p.base,paper,.24),b,.14+power*.27)
    return {
        surface=surface,frame=edgeColor,dockEdge=rail,
        dock=mix(mix(p.base,paper,0.026),b,glow*0.9),
        tile=mix(p.base,paper,.083),
        main=c,light=light,secondary=b,
        speed=mix(c,b,0.5),name=mix(b,paper,0.38)
    }
end
-- One clock for menu, overlays and effects. Closed menus defer GUI writes, never palette time.
function FX.advancePalette(dt,hidden)
    local f=theme
    local p=themes[f.index]
    local running=f.value and p.period and f.speed.value>0
    f.acc=running and (f.acc or 0)+dt or 0
    -- Пока палитра анимирована, цвет считаем каждый кадр: иначе свечение выглядит как 15 fps.
    if f.paint and not f.changed and not running then return false end
    if running then f.phase=(f.phase+min(f.acc,.12)*f.speed.value/(100*p.period))%1 end
    f.acc=0
    f.paint=paletteFrame(f)
    accent,accentLight,card=f.paint.main,f.paint.light,f.paint.tile
    if hidden then f.needsPaint=true f.changed=false end
    return true
end
local function updatePalette(dt)
    local f=theme
    if not FX.advancePalette(dt,false) and not f.needsPaint then return false end
    if f.needsPaint then f.changed=true f.needsPaint=false end
    local p,colors=themes[f.index],f.paint
    FX.tintMode()
    if FX.syncHUD then FX.safe("HUD palette",FX.syncHUD,colors) end
    FX.skyColor()
    if f.changed then
        for _,v in ipairs(f.tiles) do v.ready=false end
    end
    -- Keep a fully coloured base even if the renderer skips the gradient.
    background.BackgroundColor3=colors.surface
    local brightness=accent.R*.24+accent.G*.64+accent.B*.12
    if f.value and p.period then
        -- Keep a single foreground for the entire animation, including the wraparound.
        FX.onAccent=(not f.light and p.name~="Miami") and ink or paper
    else
        FX.onAccent=brightness>.60 and ink or paper
    end
    if panelRim then panelRim.Color=colors.frame end
    dockFace.BackgroundColor3=colors.dock
    if dockRim then dockRim.Color=colors.dockEdge end
    if panelGrad and panelGrad.Rotation~=54 then panelGrad.Rotation=54 end
    if dockGrad and dockGrad.Rotation~=68 then dockGrad.Rotation=68 end
    pill.BackgroundColor3=accent
    if pillEdge then pillEdge.Color=accentLight end
    FX.pillGlow.BackgroundColor3=accentLight
    FX.headerLine.BackgroundColor3=FX.muted
    FX.headerSplit.BackgroundColor3=FX.muted
    FX.dayButton.BackgroundColor3=card
    FX.paletteChip.BackgroundColor3=card
    if FX.chipGlass then
        FX.chipDot.BackgroundColor3=paper
        FX.chipGlass.Color=ColorSequence.new(colors.secondary,accent)
    else FX.chipDot.BackgroundColor3=accent end
    if FX.chipLine then FX.chipLine.Color=accent end
    if FX.dayLine then FX.dayLine.Color=FX.muted end
    if f.changed then FX.chipName.Text=f.value and FX.tr(p.name) or FX.tr("Off") end
    FX.badge.BackgroundColor3=brightness>.60 and mix(accent,ink,.23) or accent

    if FX.logoLine then FX.logoLine.Color=accentLight end
    tint(icons[1],paper)
    for _,p in ipairs(FX.windows) do
        p.bg.BackgroundColor3=colors.surface
        p.heading.BackgroundColor3=mix(card,accent,theme.light and .09 or .135)
        if not p.item.gallery then p.dot.BackgroundColor3=p.picker and FX.color(p.item.def) or accent end
        if p.rim then p.rim.Color=colors.frame end
    end
    -- Фон, пилюля и свечение уже покрашены выше. Перекраска карточек дорогая,
    -- поэтому её держим на 15 Гц — свечение от этого не дёргается.
    f.cardAcc=(f.cardAcc or 0)+dt
    local cardRate=FX.quality>=2 and 1/15 or 1/30
    local cardsDirty=f.changed or f.cardAcc>=cardRate
    if cardsDirty then f.cardAcc=0 end
    if cardsDirty then
    for _,t in ipairs(tabs) do
        if t==tabs[current] or #FX.windows>0 then
        for _,item in ipairs(t.cards) do
            if not item.def.accessory or item.frame.Visible then
            FX.paintCard(item)
            if item.switch then item.switch.track.BackgroundColor3=FX.switchTone(item.def,smooth(item.switch.level)) end
            if item.expanded then for _,control in ipairs(item.options) do
                if control.direct then control.cell.BackgroundColor3=mix(FX.track,accent,.16)
                elseif control.bar then control.bar.BackgroundColor3=accent
                else control.track.BackgroundColor3=mix(FX.track,accent,smooth(control.level)) end
            end
        end
    end end end end
    end
    local L=FX.languages
    L.row.BackgroundColor3=card L.bg.BackgroundColor3=FX.track
    L.icon.BackgroundColor3=mix(ink,accent,.88) L.initial.TextColor3=paper
    L.initial.Text=FX.lang=="ru" and "Я" or "A"
    L.selected.BackgroundColor3=mix(card,accent,FX.mode and .32 or .48)
    L.en.TextColor3=FX.lang=="en" and FX.text or FX.muted
    L.ru.TextColor3=FX.lang=="ru" and FX.text or FX.muted
    f.switch.track.BackgroundColor3=mix(FX.track,accent,smooth(f.switch.level))
    f.speed.control.bar.BackgroundColor3=colors.speed
    f.glow.control.bar.BackgroundColor3=accent
    f.footer.BackgroundColor3=card
    f.opacity.control.bar.BackgroundColor3=accentLight
    if f.changed then
        f.changed=false
    end
    -- true только когда карточки реально перекрашены: они и тянут за собой кадровую анимацию.
    return cardsDirty
end
function FX.hitPanel(x,y,click,context)
    local found
    for i=#FX.windows,1,-1 do
        local p=FX.windows[i]
        p.over=false
        if not found and p.open and x>=p.x and x<p.x+p.w and y>=p.y and y<p.y+p.h then found=p end
        if p.item.gallery then p.item.over=nil end
    end
    if not found then return false end
    local p=found
    if click or context then FX.front(p) end
    local u,v=(x-p.x)/zoom/p.factor,(y-p.y)/zoom/p.factor
    if p.item==theme and v<40 and u>=188 and u<237 then
        if click then selectTheme(theme.index,not theme.value) end
        return true
    end
    if v<40 then
        p.over=u>237
        if click and p.over then FX.hide(p)
        elseif click then grab={popup=p,dx=p.x-x,dy=p.y-y} end
        return true
    end
    local f=p.item
    local function range(c,top)
        local inset=c.inset or 96
        if not click or u<inset-7 or u>224 then return end
        local start=p.x+px(inset)*p.factor
        local len=p.w-px(inset+61)*p.factor
        grab={control=c,x=start,len=len}
        slideValue(c,(x-start)/len)
    end
    if f.def==FX.accs then f.hit(u,v,click,context)
    elseif f.gallery then f.hit(u,v,click or context)
    elseif f==theme then
        if v>=themeHeight then
            local z=v-themeHeight
            if z<34 and u>221 then
                f.hover="reset"
                if click then FX.resetTheme() end
            elseif z>=39 and z<39+ROW*3 then
                local d=z<39+ROW and f.speed or z<39+ROW*2 and f.glow or f.opacity
                range(d.control)
            end
        else
            for i=1,#themes do
                local dy=v-rowTop(i)
                if dy>=0 and dy<rowPitch-2 and u>=8 and u<270 then
                    f.hover=i
                    if click then selectTheme(i,true) end
                    break
                end
            end
        end
    elseif f.def==FX.configs then
        FX.profileClick(u,v,click,context)
    elseif v>=42+#f.options*ROW then
        if click and p.picker then p.picker.pick(u,v-44-#f.options*ROW,x,y) end
    elseif (click or context) and v>=42 then
        local c=f.options[1+floor((v-42)/ROW)]
        if not c then return true end
        local d=c.def
        if d.action then
            if click then FX.action(d.action) end
        elseif d.labels and f.def.combat then
            setValue(d,(d.value-1+(context and -1 or 1))%#d.labels+1)
            c.readout.Text=FX.format(d)
        elseif d.labels and d.cycle then
            setValue(d,(d.value-1+(context and -1 or 1))%#d.labels+1)
            if c.readout then c.readout.Text=FX.format(d) end
        elseif d.labels then
            p.choices.toggle()
        elseif c.bar then range(c)
        elseif click then setValue(d,not d.value) end
    end
    return true
end
local rail=box(root,"Rail",ud(1,-12,0,58),ud(0,3,1,-88),9,edge,2,scene,.55)
local thumb=box(rail,"Thumb",xy(0,0),xy(3,28),10,accent,2)
rail.Visible=false
thumb.Visible=false
local function draw(t,dt)
    if not t.page then return end
    t.fade.amount=move(t.fade.amount,1,dt/.14)
    if t.theme then animateTheme(theme,dt) end
    local y=t.rows or {} t.rows=y
    local first=t.theme and px(50) or 0
    y[1],y[2]=first,first
    for _,f in ipairs(t.cards) do
        if not f.def.accessory then
        local col=f.column
        local top=y[col]
        if f.top~=top or f.resized then
            f.frame.Position=ud((col-1)*.5,(col-1)*4,0,top)
            f.height=px(HEADER)
            f.frame.Size=ud(.5,-px(8),0,f.height)
            f.top=top f.resized=false
        end
        if f.width~=win.w or f.lang~=FX.lang or f.z~=zoom then
            local base=#f.def.name>11 and 13 or 14
            local tight=win.w<525 and #f.title.Text>11
            f.title.TextSize=px(tight and base-1 or base)
            f.width,f.lang,f.z=win.w,FX.lang,zoom
        end
        local hot=move(f.hot,f==hotCard and 1 or f.expanded and .72 or 0,dt/.12)
        if f.switch then animateControl(f.switch,dt) end
        if hot~=f.hot or f.inkLevel~=(f.switch and f.switch.level or (f.expanded and 1 or 0)) then
            f.hot=hot
            FX.paintCard(f)
        end
        if f.arrow then
            local a=move(f.level,f.expanded and 1 or 0,dt/.185)
            if a~=f.level then f.level=a f.arrow.Rotation=90*smooth(a) end
        end
        y[col]=top+f.height+px(6)
        end
    end
    local height=max(y[1]-px(6),y[2]-px(6),t.theme and px(44) or 0)
    if t.height~=height then t.page.CanvasSize=xy(0,height) t.height=height end
end
local oldW,oldH
local function animateCards(tab,dt)
    draw(tab,dt)
    if theme.expanded and not tab.theme then animateTheme(theme,dt) end
    FX.tickPanel(dt)
    if portrait.Visible then FX.art.amount=theme.light and .95 or .97 end
    local view=win.h-77
    if FX.alignPortrait or oldW~=win.w or oldH~=view then
        FX.alignPortrait=false
        FX.fitSky()
        local top=58+px(HEADER+50)-min(10,round(win.h*.022))
        local w,h=win.w-32,win.h-top-26
        local scale=max(.04,min(h/312,w/300))
        local iw,ih=round(300*scale),round(312*scale)
        if FX.raster then
            -- Растр показываем только целыми клетками (1, 2, 3 пикселя на клетку).
            -- Дробная клетка — единственная причина полос и белых пятен при растяге,
            -- поэтому при любом размере окна клетка остаётся пиксель-в-пиксель.
            if w>=300 and h>=312 then
                local s=clamp(floor(min(w/300,h/312)),1,3)
                iw,ih=300*s,312*s
            end
        end
        canvas.Size=xy(w,h)
        canvas.Position=xy(16,top)
        portrait.Size=xy(iw,ih)
        portrait.Position=xy(round((w-iw)*.5),round((h-ih)*.5))
        if FX.rasterScale then FX.rasterScale(iw/300,ih/312) end
        oldW,oldH=win.w,view
    end
    -- Пока растр не показан, перекладываем крупными порциями: это бесплатно по кадрам.
    if FX.rasterStep then FX.rasterStep(portrait.Visible and 480 or 6000) end
    local total=tab.height or 0
    local span=max(0,total-view)
    local track=view-11
    local len=clamp(round(track*view/max(total,1)),28,track)
    tab.span,tab.travel=span,track-len
    local raw=tab.page and tab.page.CanvasPosition.Y or 0
    local off=clamp(raw,0,span)
    if off~=raw then tab.page.CanvasPosition=Vector2.new(0,off) end
    if thumb.Visible~=(span>0) then thumb.Visible=span>0 rail.Visible=span>0 end
    if span==0 then return end
    local top=round(tab.travel*off/span)
    if thumb.Size.Y.Offset~=len then thumb.Size=xy(3,len) end
    if thumb.Position.Y.Offset~=top then thumb.Position=xy(0,top) end
    if thumb.BackgroundColor3~=accent then thumb.BackgroundColor3=accent end
end
local function scroll(tab,y)
    if tab.travel>0 then
        local pos=clamp(y/tab.travel,0,1)*tab.span
        tab.page.CanvasPosition=Vector2.new(0,round(pos))
    end
end
local function selectTab(index)
    if index==current then return end
    local old=tabs[current]
    if old.page then old.page.Visible=false end
    old.fade.amount=0
    current=index
    -- Полную перекраску меню на каждый клик по доку не делаем: красим только
    -- карточки новой вкладки, остальное подхватит обычный цикл 1/30 с.
    FX.wake=.22
    local t=tabs[current]
    title.Text=FX.tr(t.name)
    if t.page then
        t.page.Visible=true
    end
    for _,item in ipairs(t.cards) do FX.paintCard(item) end
    hotCard=nil
end
local function interact(t,x,y,click,context)
    if x>=win.w-19 then
    if click and (t.span or 0)>0 and y>=58 and y<win.h-30 then
        local top=thumb.Position.Y.Offset
        local len=thumb.Size.Y.Offset
        local d=y-58-top
        if d<0 or d>len then d=len/2 end
        grab={bar=t,dy=d}
        scroll(t,y-58-d)
    end
    return
end
    if not t.page or x<16 or x>=win.w-19 or y<58 or y>=win.h-19 then return end
    local width=win.w-32
    local my=y-58+(t.scroll and t.page.CanvasPosition.Y or 0)
    if t.theme and my<px(44) then
        local u=(x-16-width+px(4))/zoom
        if click and u>=-214 and u<=-6 then FX.language(u< -110 and "en" or "ru") end
        return
    end
    for _,f in ipairs(t.cards) do
        local mx=x-16-(f.column-1)*(width/2+4)
        local dy=my-(f.top or 0)
        if not f.def.accessory and mx>=0 and mx<width/2-px(8) and dy>=0 and dy<f.height then
            hotCard=f
            if f.def==FX.configs and (click or context) then FX.openConfigs(f,context==true)
            elseif context or (click and f.def.actions) then FX.show(f)
            elseif click then setValue(f.def,not f.def.value) end
            return
        end
    end
end
-- Анти-аим и резольвер из «SOSSKA HVH AIO v7.3» (Custom AA + Resolver v5).
-- Настройки — это строки карточек AntiAim и Resolver.
do
    local aim,res=FX.antiaim,FX.resolver
    local U={clamp=clamp,now=0,rev=0}
    local said={}

    function U.hudClock() return U.now end
    local function report(msg)
        msg="[Frost] "..tostring(msg)
        if said[msg] then return end
        said[msg]=true
        print(msg)
    end

    -- ================= мелкие помощники API =================
    function U.finite(n)
        return type(n)=="number" and n==n and n~=math.huge and n~=-math.huge
    end
    function U.vec3(a,b,c)
        if U.finite(a) and U.finite(b) and U.finite(c) then return Vector3.new(a,b,c) end
        if a==nil then return nil end
        local ok,x,y,z=pcall(function() return a.X,a.Y,a.Z end)
        if ok and U.finite(x) and U.finite(y) and U.finite(z) then return Vector3.new(x,y,z) end
        if type(a)=="table" then
            x,y,z=tonumber(a.x or a[1]),tonumber(a.y or a[2]),tonumber(a.z or a[3])
            if U.finite(x) and U.finite(y) and U.finite(z) then return Vector3.new(x,y,z) end
        end
        return nil
    end
    function U.clientEye()
        if not (client and client.eye_position) then return nil end
        local ok,a,b,c=pcall(client.eye_position)
        return ok and U.vec3(a,b,c) or nil
    end
    function U.eyePos()
        local v=U.clientEye()
        if v then return v end
        local cam=workspace and workspace.CurrentCamera
        if cam and cam.CFrame then return U.vec3(cam.CFrame.Position) end
        return nil
    end
    function U.localPlayer()
        if type(entity)=="table" and type(entity.get_local_player)=="function" then
            local ok,lp=pcall(entity.get_local_player)
            if ok and lp then return lp end
        end
        local ok,players=pcall(function() return game:GetService("Players") end)
        return ok and players and players.LocalPlayer or nil
    end
    function U.localAlive()
        local lp=U.localPlayer()
        if not (lp and entity and entity.is_alive) then return true end
        local ok,alive=pcall(entity.is_alive,lp)
        return not (ok and alive==false)
    end

    -- настройки карточек
    local function opt(d,i)
        local q=d and d.options and d.options[i]
        return q and q.value
    end
    local function on(d,i) return opt(d,i)==true end
    local function pick(d,i)
        local q=d and d.options and d.options[i]
        if not q then return nil end
        if q.labels then return q.labels[q.value] end
        return q.value
    end
    local function aaCall(name,...)
        if type(aa)~="table" then return false end
        local fn=aa[name]
        if type(fn)~="function" then return false end
        pcall(fn,...)
        return true
    end

    -- ================= РЕЗОЛЬВЕР =================
    local POOLS={
        ["Meta 58/86"]={58,-58,86,-86,35,-35,0},
        ["Desync mix"]={-58,58,-86,86,42,-42,0},
        ["Jitter fast"]={86,-58,72,-86,58,-42,29,-29},
        ["Low delta"]={29,-29,38,-38,18,-18,0},
    }
    local FIELDS={"Force body yaw","Override yaw offset","Override prefer body aim"}
    local db,touched={},{}
    local resOn=false

    local function entry(slot)
        local p=db[slot]
        if not p then
            p={misses=0,stage=1,hitAngle=nil,lastAngle=58,tag="READY",baim=false,w={}}
            db[slot]=p
        end
        return p
    end
    local function pool()
        return POOLS[pick(res,2)] or POOLS["Meta 58/86"]
    end
    local function missLimit()
        local v=tonumber(opt(res,9))
        if not v then return 2 end
        return math.max(1,math.min(5,math.floor(v)))
    end
    local function norm(a) return (a+180)%360-180 end
    local function num(fn,...)
        if type(fn)~="function" then return nil end
        local ok,v=pcall(fn,...)
        if ok and type(v)=="number" then return v end
        return nil
    end
    local function flagOf(fn,...)
        if type(fn)~="function" then return nil end
        local ok,v=pcall(fn,...)
        if ok and type(v)=="boolean" then return v end
        return nil
    end
    local function slotOf(e,fallback)
        local s=num(entity and entity.get_player_slot,e)
        if s~=nil then return s end
        return fallback
    end
    local function losOf(e)
        if not on(res,5) then return true end
        if not (trace and trace.line and entity and entity.get_player_hitbox_position) then return true end
        local eye=U.eyePos()
        if not eye then return true end
        local okH,a,b,c=pcall(entity.get_player_hitbox_position,e,"head")
        local head=okH and U.vec3(a,b,c) or nil
        if not head then return true end
        local okF,frac=pcall(trace.line,eye,head)
        if okF and U.finite(frac) then return frac>=0.96 end
        return true
    end
    local function metrics(e)
        local grounded=flagOf(movement and movement.is_grounded,e)
        if grounded==nil then grounded=true end
        local ducking=flagOf(movement and movement.is_ducking,e)
        if ducking==nil then ducking=flagOf(movement and movement.is_crouching,e) end
        if ducking==nil then ducking=false end
        local speed=num(movement and movement.get_speed,e)
        if speed==nil then speed=num(entity and entity.get_player_speed,e) end
        if speed==nil then speed=0 end
        local anim=nil
        if on(res,4) then
            if entity and entity.get_anim_state then
                local ok,v=pcall(entity.get_anim_state,e)
                if ok and type(v)=="table" then anim=v end
            elseif entity and entity.get_info then
                local ok,v=pcall(entity.get_info,e)
                if ok and type(v)=="table" then anim=v end
            end
        end
        return grounded,ducking,speed,anim,losOf(e)
    end
    local function score(angle,idx,p,grounded,ducking,speed,anim,visible,mode,pl)
        local s=0
        local bi=((p.stage-1)%#pl)+1
        local ba=pl[bi]
        if mode=="Brute cycle" then
            if angle==ba or idx==bi then s=s+100 end
            return s
        end
        if p.misses>0 then
            if angle==ba then s=s+100 end
            if not grounded and math.abs(angle)==86 then s=s+25 end
            return s
        end
        if p.hitAngle~=nil then
            local d=math.abs(angle-p.hitAngle)
            if d==0 then s=s+60
            elseif d<=28 then s=s+35 end
        end
        if on(res,3) then
            if not grounded and math.abs(angle)>=72 then s=s+45
            elseif ducking and math.abs(angle)==58 then s=s+40
            elseif speed>165 and (math.abs(angle)==58 or math.abs(angle)==86) then s=s+25 end
        end
        if anim then
            local dv=tonumber(anim.desync) or 0
            if math.abs(dv)>8 then
                local want=dv>0 and 1 or -1
                if (angle>0 and want>0) or (angle<0 and want<0) then s=s+35 end
            end
            local fy=tonumber(anim.goal_feet_yaw)
            local ey=tonumber(anim.eye_angles_y)
            if fy~=nil and ey~=nil then
                local d=norm(fy-ey)
                if math.abs(d)>10 then
                    local want=d>0 and 1 or -1
                    if (angle>0 and want>0) or (angle<0 and want<0) then s=s+30 end
                end
            end
        end
        if mode=="Freestand peek" then
            if not visible and math.abs(angle)>=72 then s=s+45
            elseif visible and math.abs(angle)==58 then s=s+35 end
        end
        return s
    end
    local function resolve(p,grounded,ducking,speed,anim,visible)
        local mode=pick(res,1) or "Push adaptive"
        local pl=pool()
        local best=pl[((p.stage-1)%#pl)+1] or 58
        local bs=-1e9
        for i=1,#pl do
            local sc=score(pl[i],i,p,grounded,ducking,speed,anim,visible,mode,pl)
            if sc>bs then bs=sc best=pl[i] end
        end
        local tag="PUSH"
        if mode=="Brute cycle" then tag=string.format("BRT#%d",p.stage)
        elseif p.misses>0 then tag=string.format("MISS#%d",p.stage)
        elseif p.hitAngle~=nil and math.abs(best-p.hitAngle)<=28 then tag="HIT-LOCK"
        elseif not grounded then tag="AIR"
        elseif ducking then tag="DUCK"
        elseif anim and math.abs(tonumber(anim.desync) or 0)>8 then tag="ANIM"
        elseif mode=="Freestand peek" then tag=(visible and "FS-PEEK" or "FS-HIDE")
        elseif speed>165 then tag="RUN" end
        return best,tag
    end
    local function bodyAim(p,grounded,ducking)
        local mode=pick(res,7) or "Smart (no 98 cut)"
        local cur=nil
        if type(rage)=="table" and type(rage.get_target)=="function" then
            local ok,v=pcall(rage.get_target)
            if ok then cur=v end
        end
        local head=cur and tonumber(cur.head_damage) or 0
        local body=cur and tonumber(cur.damage) or 0
        if mode=="Always body" then return true end
        if mode=="Head first" then return p.misses>=3 end
        if mode=="2 misses body" then return p.misses>=2 end
        if head>=85 and p.misses==0 then return false end
        if p.misses>=2 then return true end
        if (not grounded or ducking) and body>0 then return true end
        if head<=0 and body>0 then return true end
        return false
    end
    local function send(e,i,value)
        if not (plist and plist.set) then return end
        local t=touched[e]
        if not t then
            t={}
            for j=1,#FIELDS do
                local ok,v=pcall(plist.get,e,FIELDS[j])
                t[j]=ok and v or nil
            end
            touched[e]=t
        end
        if t["w"..i]~=value then
            t["w"..i]=value
            pcall(plist.set,e,FIELDS[i],value)
        end
    end
    local function forget(e)
        local t=touched[e]
        touched[e]=nil
        if not t then return end
        for j=1,#FIELDS do
            if t[j]~=nil and t["w"..j]~=nil then pcall(plist.set,e,FIELDS[j],t[j]) end
        end
    end
    local function syncBuiltIn()
        if not (on(res,8) and type(rage)=="table" and type(rage.set_resolver_enabled)=="function") then return end
        if type(rage.set_resolver_mode)=="function" then
            local m=pick(res,1)
            if m=="Brute cycle" then pcall(rage.set_resolver_mode,"Brute-force")
            elseif m=="Freestand peek" then pcall(rage.set_resolver_mode,"Freestanding")
            else pcall(rage.set_resolver_mode,"Adaptive") end
        end
        pcall(rage.set_resolver_enabled,true)
    end
    local function resTick()
        if not res.value then return end
        if not (entity and entity.get_enemies and entity.is_alive and plist and plist.set) then return end
        syncBuiltIn()
        local ok,list=pcall(entity.get_enemies)
        if not (ok and type(list)=="table") then return end
        local seen={}
        for i=1,#list do
            local e=list[i]
            if flagOf(entity.is_alive,e) then
                seen[e]=true
                local p=entry(slotOf(e,i))
                local grounded,ducking,speed,anim,visible=metrics(e)
                if p.misses>0 and speed>235 and on(res,6) then p.misses=0 end
                if p.misses>missLimit() and p.stage>1 then
                    p.misses=0
                    p.stage=1
                end
                local ang,tag=resolve(p,grounded,ducking,speed,anim,visible)
                p.lastAngle,p.tag=ang,tag
                p.baim=bodyAim(p,grounded,ducking)
                send(e,1,true)
                send(e,2,ang)
                send(e,3,p.baim and "Force" or "-")
            end
        end
        for e in pairs(touched) do
            if not seen[e] then forget(e) end
        end
    end
    local function restore()
        for e in pairs(touched) do forget(e) end
        db={}
    end
    local function targetOf(e)
        if type(e)~="table" then return nil end
        return e.target or e.player
    end
    local function onHit(e)
        local t=targetOf(e)
        if t==nil then return end
        local p=entry(slotOf(t,t))
        p.misses=0
        p.hitAngle=p.lastAngle
        p.tag="HIT"
    end
    local function onMiss(e)
        local t=targetOf(e)
        if t==nil then return end
        local p=entry(slotOf(t,t))
        local reason=string.lower(tostring((type(e)=="table" and e.reason) or ""))
        if string.find(reason,"resolver",1,true) then
            p.misses=p.misses+1
            p.hitAngle=nil
            local cap=math.min(#pool(),missLimit())
            p.stage=(p.stage%cap)+1
            p.tag="RMISS"
        elseif string.find(reason,"spread",1,true) then
            p.tag="SPRD"
        elseif string.find(reason,"occlusion",1,true) then
            p.tag="OCCL"
        end
    end
    local function newRound() db={} end
    local bound={}
    local function bindEvents()
        local handlers={aim_hit=onHit,aim_miss=onMiss,round_start=newRound}
        for name,fn in pairs(handlers) do
            if not bound[name] then
                client.set_event_callback(name,function(...)
                    if not dead and res.value then
                        local ok,err=pcall(fn,...)
                        if not ok then report("Resolver: "..tostring(err)) end
                    end
                end)
                bound[name]=true
            end
        end
    end
    U.restore=restore
    U.handlers=nil

    -- ================= АНТИ-АИМ =================
    local inv=false
    local lastSwap,nextSwap=0,0.35
    local manFlip,lastMan=false,0
    local aimOn=false

    local function inverter(now)
        local m=pick(aim,7)
        if m=="Normal" then inv=false return end
        if m=="Inverted" then inv=true return end
        if m=="Fast swap" then
            if now-lastSwap>=0.18 then
                lastSwap=now
                inv=not inv
            end
            return
        end
        if now-lastSwap>=nextSwap then
            lastSwap=now
            inv=not inv
            nextSwap=0.22+math.random()*0.42
        end
    end
    local function manualYaw(now)
        local m=pick(aim,1)
        if m=="Left (-90)" then return -90 end
        if m=="Right (+90)" then return 90 end
        if m=="Auto swap L/R" then
            if now-lastMan>=0.65 then
                lastMan=now
                manFlip=not manFlip
            end
            if manFlip then return 90 end
            return -90
        end
        return nil
    end
    local function aaTick(now)
        if not U.localAlive() then return end
        if type(aa)~="table" then error("AA API unavailable") end
        inverter(now)

        local pm=pick(aim,5)
        if pm=="Up (89)" then
            aaCall("override_pitch","Up")
        elseif pm=="Defensive flick" then
            if math.floor(now*18)%6==0 then
                aaCall("override_pitch",89)
            else
                aaCall("override_pitch","Down")
            end
        else
            aaCall("override_pitch","Down")
        end

        local man=manualYaw(now)
        if man~=nil then
            local ref=string.lower(tostring(pick(aim,2) or "Camera"))
            -- если в движке нет override_yaw, пишем смещением
            if not aaCall("override_yaw",man,ref) then
                aaCall("override_yaw_offset",man)
            end
            if on(aim,3) then
                aaCall("override_yaw_modifier",function(t)
                    return math.sin(t*0.45)*10
                end)
            else
                aaCall("override_yaw_modifier","Disabled")
            end
        else
            if not aaCall("override_yaw",180,"camera") then
                aaCall("override_yaw_offset",180)
            end
            local yb=pick(aim,4)
            if yb=="Spin / chaos" then
                aaCall("override_yaw_modifier","Spin",28)
            elseif yb=="Backwards + sway" then
                aaCall("override_yaw_modifier",function(t)
                    return math.sin(t*0.4)*34
                end)
            else
                aaCall("override_yaw_modifier",function(t)
                    local step=(math.floor(t*12)%2==0) and 14 or -14
                    return step+math.sin(t*0.55)*16
                end)
            end
        end

        if on(aim,10) then
            local dl=pick(aim,6)
            local deg=(dl=="Mid 58°") and 58 or 86
            aaCall("override_body_yaw",true)
            aaCall("override_inverter",inv)
            aaCall("override_desync_limits",deg,deg)
            if dl=="Asymmetric mix" then
                local s=inv and -1 or 1
                aaCall("override_desync",s*36,-s*deg)
            end
        else
            aaCall("override_body_yaw",false)
        end

        local fl=pick(aim,9)
        local ticks=0
        if fl=="Push (6t)" then ticks=6
        elseif fl=="Auto (8t)" then ticks=8
        elseif fl=="High (12t)" then ticks=12 end
        if ticks>0 then
            aaCall("override_fake_lag",true)
            aaCall("override_fake_lag_limit",ticks)
            aaCall("override_fake_lag_variability",28)
        else
            aaCall("override_fake_lag",false)
        end

        if on(aim,8) and type(rage)=="table" and type(rage.is_double_tap_charged)=="function" then
            local ok,charged=pcall(rage.is_double_tap_charged)
            if ok and charged and type(aa.is_fake_lag_choking)=="function" then
                local ok2,choking=pcall(aa.is_fake_lag_choking)
                if ok2 and choking and type(rage.shift_ticks)=="function" then
                    pcall(rage.shift_ticks,6,false)
                end
            end
        end
    end

    -- ================= ЦИКЛ =================
    local delay=0
    function FX.combatStep(dt)
        if not (aim.value or res.value) then
            if aimOn then
                aimOn=false
                if type(aa)=="table" and type(aa.reset)=="function" then pcall(aa.reset) end
            end
            if resOn then
                resOn=false
                restore()
            end
            return
        end
        U.now=U.now+min(dt,.2)
        delay=delay-dt
        local poll=delay<=0
        if poll then
            local interval=(globals and globals.tickinterval and globals.tickinterval()) or 1/64
            delay=max(.004,min(.033,interval))+max(delay,-.003)
        end

        if aim.value then
            aimOn=true
            if poll then
                local ok,err=pcall(aaTick,U.now)
                if not ok then report("AA: "..tostring(err)) end
            end
        elseif aimOn then
            aimOn=false
            if type(aa)=="table" and type(aa.reset)=="function" then pcall(aa.reset) end
        end

        if res.value then
            resOn=true
            bindEvents()
            if poll then
                local ok,err=pcall(resTick)
                if not ok then report("Resolver: "..tostring(err)) end
            end
        elseif resOn then
            resOn=false
            restore()
        end
    end
    function FX.endCombat()
        if type(aa)=="table" and type(aa.reset)=="function" then pcall(aa.reset) end
        restore()
        aimOn,resOn=false,false
    end
    -- совместимость со старым кодом
    function FX.resetAngles()
        if type(aa)=="table" and type(aa.reset)=="function" then pcall(aa.reset) end
    end
end

-- Клан-тег. Текст живёт в капсуле через API движка (clantag.set / set_frames /
-- reset), режимы и задержка — из присланной луашки.
do
    local tag=FX.clantag
    local TEXT="H32rtn3ssBr2k3"
    local applied=nil
    local warned=false

    local function clear()
        applied=nil
        if type(clantag)=="table" and type(clantag.reset)=="function" then
            pcall(clantag.reset)
        end
    end
    local function report(msg)
        if warned then return end
        warned=true
        print("[Frost] ClanTag: "..msg)
    end

    function FX.clanClear() clear() end

    function FX.clanStep()
        if not tag.value then
            if applied~=nil then clear() end
            return
        end
        if type(clantag)~="table" then
            report("API недоступен")
            return
        end
        local mode=tag.options[1].value or 1
        local delay=(tag.options[2].value or 30)/100
        local key=tostring(mode).."|"..tostring(delay)
        if applied==key then return end

        local ok
        if mode==3 then
            ok=pcall(clantag.set_frames,{
                "★ "..TEXT.." ★",
                "☆ "..TEXT.." ☆",
                "✦ "..TEXT.." ✦",
                "✧ "..TEXT.." ✧"
            },delay)
        elseif mode==1 then
            ok=pcall(clantag.set,TEXT,"typewriter",delay)
        elseif mode==2 then
            ok=pcall(clantag.set,TEXT,"marquee",delay)
        else
            ok=pcall(clantag.set,TEXT,"static")
        end
        if ok then
            applied=key
        else
            applied=nil
            report("clantag.set не сработал")
        end
    end
end

-- Локальная 3D-модель. Детали не привариваются к аватару и не участвуют
-- в столкновениях, касаниях или пространственных запросах.
local wingStep,wingClear
do
    local config=wings.options
    local rig,scene3D,player,previous
    local C,A,V
    local sin,cos,pi,sqrt=math.sin,math.cos,math.pi,math.sqrt
    -- Координаты в системе правой лопатки. Кончик пера задаётся отдельно
    -- от основания. Левое крыло строится отражением той же геометрии.
    local pivots={{0,0,0},{.91,.73,.11},{2.13,1.58,.22}}
    -- Секция, начало, конец, ширина, слой, изгиб.
    local pattern={
        {3,2.00,1.48,5.45,3.98,.52,1, .17},
        {3,2.12,1.55,5.85,3.38,.58,1, .16},
        {3,2.15,1.54,6.00,2.72,.60,1, .14},
        {3,2.12,1.52,5.98,2.04,.60,1, .11},
        {3,2.09,1.54,5.80,1.37,.62,1, .065},
        {3,2.03,1.49,5.51,.74,.62,1, .01},
        {3,1.98,1.49,5.10,.14,.63,1,-.04},
        {3,1.92,1.44,4.62,-.36,.63,1,-.07},
        {3,1.83,1.41,4.09,-.78,.65,1,-.09},
        {2,1.82,1.39,3.56,-1.10,.67,1,-.13},
        {2,1.56,1.15,3.06,-1.32,.68,1,-.16},
        {2,1.29,.96,2.57,-1.47,.66,1,-.16},
        {2,1.06,.77,2.09,-1.55,.61,1,-.15},
        {1,.79,.55,1.64,-1.54,.59,1,-.12},
        {1,.55,.37,1.18,-1.45,.54,1,-.10},
        {1,.32,.14,.78,-1.25,.48,1,-.08},
        {3,1.86,1.44,4.49,2.89,.50,2, .14},
        {3,1.90,1.46,4.56,2.38,.58,2, .12},
        {3,1.90,1.43,4.53,1.80,.60,2, .09},
        {3,1.91,1.45,4.40,1.28,.62,2, .04},
        {3,1.88,1.42,4.13,.77,.62,2,-.01},
        {3,1.86,1.36,3.81,.34,.62,2,-.04},
        {2,1.78,1.29,3.40,-.01,.60,2,-.08},
        {2,1.58,1.21,2.94,-.29,.62,2,-.12},
        {2,1.39,1.03,2.49,-.50,.65,2,-.12},
        {2,1.16,.83,2.03,-.64,.62,2,-.13},
        {1,.87,.61,1.59,-.68,.56,2,-.11},
        {1,.56,.39,1.17,-.66,.53,2,-.08},
        {1,.28,.16,.74,-.62,.49,2,-.06},
        {3,1.85,1.47,3.72,2.44,.48,3,.12},
        {3,1.81,1.43,3.60,1.92,.52,3,.09},
        {3,1.77,1.42,3.46,1.45,.56,3,.03},
        {2,1.63,1.26,3.18,1.04,.59,3,-.03},
        {2,1.49,1.20,2.87,.74,.57,3,-.05},
        {2,1.26,.98,2.48,.46,.54,3,-.08},
        {2,1.05,.80,2.12,.24,.53,3,-.09},
        {2,.86,.61,1.72,.05,.51,3,-.11},
        {1,.60,.44,1.33,-.10,.48,3,-.10},
        {1,.32,.21,.97,-.16,.47,3,-.08},
        {1,.09,.07,.61,-.28,.43,3,-.07},
        -- Верхний край и плечо закрывают стыки при сгибе.
        {1,-.09,-.04,.78,.62,.49,4,0},
        {1,.16,.22,1.19,.99,.51,4,0},
        {1,.50,.53,1.59,1.30,.54,4,0},
        {2,.84,.83,2.06,1.61,.56,4,0},
        {2,1.18,1.10,2.45,1.87,.53,4,0},
        {2,1.62,1.41,2.91,2.06,.46,4,0},
        {3,1.95,1.61,3.29,2.20,.38,4,0},
    }
    local palettes={
        {"90A7D9","E3F0FF","5769A6","FFF6DD","AEC8F2","EAFBFF","9CAFD5","D5E3FC","FCFCFF","FEF4D6"},
        {"282440","7260B0","13132A","D7B5FF","473864","8574BE","221A38","433E73","AB92ED","E5D5FF"}
    }
    for _,row in ipairs(palettes) do for i,code in ipairs(row) do row[i]=hex(code) end end
    local function clear()
        if rig then
            local model=rig.model
            rig=nil
            pcall(function() model:Destroy() end)
        end
        previous=nil
    end
    wingClear=clear
    local function add(section,offset,sz,tone,wedge)
        local p=Instance.new("Part")
        p.Anchored=true
        p.CanCollide=false
        p.CanTouch=false
        p.CanQuery=false
        p.CastShadow=false
        p.Size=sz
        p.Name=wedge and "Vane" or "Plume"
        p.Color=palettes[rig.palette][tone]
        p.Material=rig.fabric
        p.Reflectance=0
        if wedge then
            p.Shape=Enum.PartType.Wedge
        else
            local mesh=Instance.new("SpecialMesh")
            mesh.MeshType=Enum.MeshType.Sphere
            mesh.Parent=p
        end
        p.Parent=rig.model
        local n=#rig.parts+1
        rig.parts[n]=p
        rig.spec[n]={section,offset,sz,tone}
        if rig.joints then
            local weld=Instance.new("Weld")
            weld.Part0=rig.anchors[section]
            weld.C0=offset
            weld.Part1=p
            weld.Parent=p
            p.Massless=true
            p.Anchored=false
            rig.joints[n]=weld
        end
    end
    local function feather(i,s)
        local d=pattern[i]
        if rig.lite and ((d[7]==2 and i%2==0) or (d[7]==3 and i%2==0) or (d[7]==4 and i%2==1)) then return end
        local section=d[1]+(s<0 and 3 or 0)
        local h=pivots[d[1]]
        local x,y,w,k,bend=d[2],d[3],d[6],d[7],d[8]
        local dx,dy=d[4]-x,d[5]-y
        local variation=sin(i*4.31)
        if k==1 then
            dx=dx*(1.025+.042*variation)
            dy=dy+.097*cos(2.27*i)+.57*max(0,1-i/6)-.27*max(0,(i-8)/8)
            w=w*.98
        end
        local len=sqrt(dx*dx+dy*dy)
        local angle=math.atan2 and math.atan2(dy,dx) or math.atan(dy/dx)
        local z=.105*x+.102*(k-1)+.017*sin(i*1.52)
        local base=C(s*(x-h[1]),y-h[2],z-h[3])*A(.06*variation,-s*(.12+.05*variation),0)*A(0,0,s>0 and angle or pi-angle)*A(.16+.075*variation,0,0)
        -- Выпуклое основание, изогнутое опахало и светлый стержень.
        local thickness=k==1 and .058 or k==2 and .074 or k==3 and .098 or .132
        if not rig.mesh then
            -- Упрощённое опахало для окружений без SpecialMesh.
            local tip=base*C(-.04*len,0,0)
            for sign=-1,1,2 do
                local width=w*(.59+.04*sign*s)
                local cf=tip*C(.52*len,sign*width*.5,0)*A(0,-pi*.5,sign<0 and pi or 0)
                add(section,cf,V(thickness,width,1.04*len),k==4 and 9 or k==3 and 8 or k==2 and 5 or (sign==s and 2 or 3),true)
            end
            return
        end
        if k>1 or rig.lite then
            local tone=k==1 and (i%2==0 and 1 or 2) or k==2 and (i%3==0 and 8 or 5) or
                k==3 and (i%2==0 and 6 or 8) or (i%2==0 and 9 or 10)
            add(section,base*C(.46*len,0,0),V(1.09*len,w*(rig.lite and 1.17 or 1),thickness),tone)
            return
        end
        -- Три сужающиеся секции повторяют кривизну махового пера.
        local heel=base*A(0,0,-s*bend*.91)
        local middle=heel*C(.37*len,0,0)*A(0,-.045,s*bend*.86)
        local tip=middle*C(.31*len,0,0)*A(0,-.036,s*(bend*.92+.04))
        local tone=i%3==0 and 3 or 1
        add(section,heel*C(.28*len,0,0),V(.784*len,w,thickness),tone)
        add(section,middle*C(.157*len,-s*.018*w,.005),V(.697*len,w*.75,thickness*.84),i%3==0 and 1 or 2)
        add(section,tip*C(.125*len,-s*.041*w,.004),V(.486*len,w*.416,thickness*.66),i%3==0 and 2 or 8)
        if i<=10 then
            add(section,middle*C(.17*len,0,.043),V(.664*len,.024,.021),4)
        end
    end
    local function spring(a,goal,frequency,dt)
        -- Точное решение затухающей пружины при постоянной цели на интервале dt.
        local x=a[1]-goal
        local v=a[2]
        local phase=.8*frequency*dt
        local decay=math.exp(-.6*frequency*dt)
        local c=cos(phase)
        local k=sin(phase)/(.8*frequency)
        a[1]=goal+decay*(x*c+(v+.6*frequency*x)*k)
        a[2]=decay*(v*c-(frequency*frequency*x+.6*frequency*v)*k)
        return a[1]
    end
    local function init()
        scene3D=game:GetService("Workspace")
        player=game:GetService("Players").LocalPlayer
        C,A,V=CFrame.new,CFrame.Angles,Vector3.new
        local container=Instance.new("Model")
        rig={lite=FX.lite(),model=container,parts={},spec={},offsets={},poses={},bones={},index=1,clock=0,
             palette=config[5].value and 2 or 1,bulk=true,open=0}
        container.Name="FrostWings"
        rig.fabric=Enum.Material.SmoothPlastic
        pcall(function() rig.fabric=Enum.Material.Fabric or rig.fabric end)
        -- Шесть локальных опор несут всё оперение. Суставы не связаны с физикой игрока.
        local sample
        local ok=pcall(function()
            sample=Instance.new("Weld")
            sample.C0=C(0,0,0)
        end)
        if sample then sample:Destroy() end
        if ok then
            rig.joints,rig.anchors={},{}
            for i=1,6 do
                local p=Instance.new("Part")
                p.Name="FrostBone"
                p.Anchored=true p.CanCollide=false p.CanTouch=false p.CanQuery=false
                p.CastShadow=false p.Transparency=1 p.Size=V(.055,.055,.055)
                p.Parent=container
                rig.anchors[i]=p
            end
        end
        local probe
        rig.mesh=pcall(function()
            probe=Instance.new("SpecialMesh")
            probe.MeshType=Enum.MeshType.Sphere
        end)
        if probe then probe:Destroy() end
    end
    local function prepare()
        -- Не создаём всю модель за один кадр. До готовности она вне сцены.
        local first=rig.index
        for i=first,min(first+(first<=16 and 2 or 4),#pattern) do
            feather(i,1)
            feather(i,-1)
            rig.index=i+1
        end
    end
    local function proportion(size)
        local row=config[5].value and 2 or 1
        local tint=wings.paint~=0 and FX.color(wings) or nil
        local recolor=rig.tone~=tint or row~=rig.palette
        if size==rig.size and not recolor then return end
        local colors=palettes[row]
        if recolor and tint then
            colors={}
            for i,base in ipairs(palettes[row]) do
                local depth=base.R*.33+base.G*.52+base.B*.15
                colors[i]=mix(ink,tint,clamp(depth*(row==2 and 1.65 or 1),.18,1))
                if i==4 or i==9 or i==10 then colors[i]=mix(colors[i],paper,i==4 and .67 or .34) end
            end
        end
        rig.tone=tint
        for j,spec in ipairs(rig.spec) do
            if size~=rig.size then
                local cf=spec[2]
                rig.offsets[j]=cf+cf.Position*(size-1)
                rig.parts[j].Size=spec[3]*size
                if rig.joints then rig.joints[j].C0=rig.offsets[j] end
            end
            if recolor then rig.parts[j].Color=colors[spec[4]] end
        end
        rig.size,rig.palette=size,row
    end
    local function locate()
        if not player then player=game:GetService("Players").LocalPlayer end
        local char=player and player.Character
        if not char then return end
        local hum=char:FindFirstChildOfClass("Humanoid")
        if hum and hum.Health<=0 then return end
        local skin=char:FindFirstChild("VisualSkin")
        local function chest(m)
            if not m then return end
            local nested=m==skin
            local p=m:FindFirstChild("UpperTorso",nested) or m:FindFirstChild("Torso",nested)
            if p and p:IsA("BasePart") then return p end
        end
        local bone=chest(skin) or chest(char) or char:FindFirstChild("HumanoidRootPart")
        if not bone then return end
        local camera=scene3D.CurrentCamera
        local head=char:FindFirstChild("Head")
        local hidden=camera and head and head:IsA("BasePart") and (camera.CFrame.Position-head.Position).Magnitude<1.12
        if hidden then return end
        return bone
    end
    local function setupPose(bone,cf,dt)
        local r=rig
        local sx,sy,sz=bone.Size.X,bone.Size.Y,bone.Size.Z
        local size=clamp(sx/2,.67,1.6)*config[1].value/100
        proportion(size)
        local reset=not previous or dt>.18
        if not reset and (previous.Position-cf.Position).Magnitude>7 then reset=true end
        if reset then
            if not previous then r.open=0 end
            previous=cf
            r.flap,r.reach,r.twist,r.tip={0,0},{0,0},{0,0},{0,0}
        end
        dt=clamp(dt,.001,.08)
        local delta=cf:VectorToObjectSpace((cf.Position-previous.Position)/dt)
        local vy=clamp((cf.Position.Y-previous.Position.Y)/dt,-65,65)
        local localLook=previous:VectorToObjectSpace(cf.LookVector)
        local turn=clamp(localLook.X/dt,-6,6)
        local pitch=clamp(localLook.Y/dt,-4,4)
        previous=cf
        local speed=clamp(sqrt(delta.X*delta.X+delta.Z*delta.Z)/20,0,1.4)
        local physics=config[4].value
        if physics and not reset then
            local last=r.lastVy or 0
            if last<=8 and vy>8 then
                r.flap[2]=r.flap[2]+1.4
            elseif last< -7 and vy>=-2 then
                local impact=clamp(-last,0,70)
                r.reach[2]=r.reach[2]-min(impact*.16,8)
                r.flap[2]=r.flap[2]+min(impact*.03,1.6)
            end
        end
        r.lastVy=physics and vy or 0
        if not physics then speed,vy,turn,pitch=0,0,0,0 end
        r.clock=r.clock+dt*(1.72+speed*2.15)
        local lift=physics and (sin(r.clock)*(.052+.058*speed)-.0047*vy+.052*pitch) or 0
        local flap=spring(r.flap,lift,10,dt)
        local drag=spring(r.reach,speed*.18+clamp(-vy*.005,-.08,.16),8,dt)
        local bank=spring(r.twist,turn*.043+(physics and clamp(delta.X*.005,-.12,.12) or 0),11,dt)
        local tip=spring(r.tip,flap,6.1,dt)
        local motion=config[3].value/100
        r.open=move(r.open,1,dt/.48)
        local fold=1-smooth(r.open)
        local spread=config[2].value/100
        r.spread=approach(r.spread or spread,spread,14,dt)
        local closed=1-r.spread
        local z=sz*.5+.035
        local y=sy*.165
        local attach=bone:FindFirstChild("BodyBackAttachment")
        if attach and attach:IsA("Attachment") then
            z=max(z,attach.Position.Z+.035)
            y=clamp(attach.Position.Y+sy*.14,-sy*.25,sy*.36)
        end
        for j=0,1 do
            local s=j==0 and 1 or -1
            local base=cf*C(s*sx*.176,y,z)
            local sweep=clamp(.04+.73*closed+.42*fold+motion*(drag+s*bank*.63),.025,1.23)
            local rise=.108-.52*closed-.48*fold+motion*(flap+s*bank*.45)
            local first=base*A(0,-s*sweep,s*rise)
            local mid=first*C(s*.91*size,.73*size,.11*size)*A(0,-s*(.19*closed+.16*fold),s*motion*(tip*.5-flap*.14))
            local endBone=mid*C(s*1.22*size,.85*size,.11*size)*
                A(.08*motion*tip,s*(.024+.09*motion*tip),s*(motion*(1.16*tip-.56*flap+(physics and .028*sin(r.clock-1.18) or 0))-.26*closed+.095-.24*fold))
            r.bones[1+j*3],r.bones[2+j*3],r.bones[3+j*3]=first,mid,endBone
        end
    end
    local function update(dt)
        if rig and rig.lite~=FX.lite() then clear() end
        if not rig then init() end
        local r=rig
        local bone=locate()
        if not bone then
            if r.shown then r.model.Parent=nil r.shown=false end
            previous=nil
            return
        end
        if r.index<=#pattern then prepare() return end
        setupPose(bone,bone.CFrame,dt)
        if r.joints then
            for j=1,6 do r.anchors[j].CFrame=r.bones[j] end
            if not r.shown then r.model.Parent=scene3D r.shown=true end
            return
        end
        for j,d in ipairs(r.spec) do r.poses[j]=r.bones[d[1]]*r.offsets[j] end
        if r.shown and r.bulk then
            r.bulk=pcall(function()
                scene3D:BulkMoveTo(r.parts,r.poses,Enum.BulkMoveMode.FireCFrameChanged)
            end)
        end
        if not r.shown or not r.bulk then
            for j,p in ipairs(r.parts) do p.CFrame=r.poses[j] end
        end
        if not r.shown then r.model.Parent=scene3D r.shown=true end
    end
    wingStep=function(dt)
        if not wings.value or not FX.accs.value then
            if rig then clear() end
            return
        end
        if rig and not rig.joints and rig.shown then
            rig.delta=(rig.delta or 0)+dt
            if rig.delta<1/(rig.lite and 30 or 60)-.0001 then return end
            dt=rig.delta rig.delta=0
        end
        local ok,err=pcall(update,dt)
        if not ok then
            clear()
            wings.value=false
            print("[Frost Wings] "..tostring(err))
        end
    end
end
-- Состояние эффектов отделено от дерева ScreenGui. Обновляется и при закрытом меню.
-- Источники внешнего вида: furry2.txt, catboy.txt (R15 и R6), furry1.txt.
-- Поля детали: кость, название, меш, текстура, масштаб XYZ, смещение XYZ, углы XYZ, размер XYZ.
FX.looks={
    white={rig=15,shirt="rbxassetid://7948139857",pants="rbxassetid://7948143486",face="rbxassetid://144080495",skin="F8F8F8",torso="F8F8F8",legs="F8F8F8",parts={
    {"Head","Plane.004Accessory","rbxassetid://13473746811","rbxassetid://13473746821",1,1,1,0.012878,0.436448,0.033299,3.129477,0.005589,3.139927,2.086685,2.054889,1.938846},
    {"LowerTorso","White fox tail","rbxassetid://13513587670","rbxassetid://13513489036",1,1.05,1,-0.011854,-0.755707,1.564914,0,0,0,1.08423,2.065295,2.574502}
}},
    guest15={rig=15,shirt="rbxassetid://10726134714",pants="rbxassetid://10726283526",face="rbxassetid://15431991",skin="F8F8F8",torso="F8F8F8",legs="111111",parts={
    {"Head","FluffyEars","rbxassetid://5437810334","rbxassetid://5457429757",1.05,1.049999,1.049999,0.000276,0.883231,-0.090556,0,0,0,1.632601,0.948651,0.637379},
    {"Head","Meshes/bellbopsAccessory","rbxassetid://6978376105","rbxassetid://6978376791",1,1,1,0,0.695092,-0.421741,0,0,0,1.494672,0.438792,0.438822},
    {"Head","Robloxclassicred","rbxassetid://46834172","rbxassetid://47991609",1.05,1.049999,1.05,0,0.55,-0.099999,0,0,0,1.240155,0.605714,1.638641},
    {"Head","CuteBlush2Accessory","rbxassetid://10716127315","rbxassetid://10437831634",1,1,1,-0.010196,0.070082,-0.521202,-3.141593,0,3.141593,0.783976,0.144245,0.14708},
    {"LowerTorso","Cat Tail","rbxassetid://9363043151","rbxassetid://7076464762",1,1,1,0.034729,0.044947,1.005196,0,0,0,1.493801,2.384876,1.867083}
}},
    guest6={rig=6,shirt="rbxassetid://10726134714",pants="rbxassetid://10726283526",face="rbxassetid://15431991",skin="F8F8F8",torso="F8F8F8",legs="111111",parts={
    {"Head","FluffyEars","rbxassetid://5437810334","rbxassetid://5457429757",1.05,1.05,1.05,0.000276,0.883231,-0.090284,0,0,0,1,1,1},
    {"Head","Meshes/bellbopsAccessory","rbxassetid://6978376105","rbxassetid://6978376791",1,1,1,0,0.695092,-0.421469,0,0,0,1,1,1},
    {"Head","Robloxclassicred","rbxassetid://46834172","rbxassetid://47991609",1.05,1.05,1.05,0,0.55,-0.099728,0,0,0,1,1,2},
    {"Head","CuteBlush2Accessory","rbxassetid://10716127315","rbxassetid://10437831634",1,1,1,-0.010195,0.070082,-0.52093,-3.141593,0,3.141593,1,1,1},
    {"Torso","Cat Tail","rbxassetid://9363043151","rbxassetid://7076464762",1,1,1,0.034729,-0.755082,1.005196,0,0,0,1,1,1}
}},
    dragon={rig=6,shirt="rbxassetid://5506245571",pants="rbxassetid://10502715892",face="rbxasset://textures/face.png",skin="F8F8F8",torso="111111",legs="F8F8F8",parts={
    {"Head","Group1","rbxassetid://13354523734","rbxassetid://13355506308",1,1,1,0.00771,0.359057,0.031022,-3.141593,0,3.141593,1,1,1},
    {"Head","Cute Gray Circle Glasses (Fits Kemono Heads)","rbxassetid://12896449476","rbxassetid://12886828299",1,1,1,-0.000216,-0.080819,-0.30581,-3.141593,0,3.141593,1,1,1},
    {"Torso","White Neck Fluff","rbxassetid://6564305355","rbxassetid://6550829139",1,1,1,0.000458,0.739429,-0.038179,-3.141593,0,3.141593,1,1,1},
    {"Torso","OrangeCape","rbxassetid://4807627165","rbxassetid://5732276107",1,1,1,-0.02433,-0.681532,0.557443,-3.0615,0,-3.141593,3,4,1},
    {"Torso","KemonoDragonTailGrey","rbxassetid://10432385239","rbxassetid://10430254381",1,1,1,0,-1.227955,2.084945,0,0,0,1,1,1},
    {"Head","Spiky White Anime Hair","rbxassetid://7805064587","rbxassetid://7805064828",1,1,1,-0.003239,0.406474,0.186585,-3.141593,0,3.141593,1,1,1},
    {"Head","TrafficCone","rbxassetid://1082802","rbxassetid://1082804",1,1,1,0,1.382523,0.176777,0.197395,0,0,1,2,1}
}}
}
function FX.install()
    local opt=FX.opt
    local sin,cos,pi,sqrt=math.sin,math.cos,math.pi,math.sqrt
    local ice,sky,mint,gold,orange=hex("BBECFF"),hex("56C1FF"),hex("5BF9CA"),hex("FFDA80"),hex("FF8242")
    local violet,snow,night,metal=hex("B999FF"),hex("F3FAFF"),hex("121524"),hex("313850")
    local C,A,V,D
    local env={age=0,dt=0}
    local jobs={}
    local function effect(def,fn,cleanup,when)
        jobs[#jobs+1]={def=def,run=fn,clear=cleanup,when=when}
    end
    local function dispose(obj)
        if obj then pcall(function() obj:Destroy() end) end
    end
    local function prop(obj,key)
        if not obj then return nil end
        local ok,value=pcall(function() return obj[key] end)
        if ok then return value end
    end
    local function change(list,obj,key,value)
        if not obj then return end
        local old=prop(obj,key)
        if old==nil or old==value then return end
        if pcall(function() obj[key]=value end) then
            list[#list+1]={obj,key,old,prop(obj,key)}
        end
    end
    local function undo(item)
        if item[1][item[2]]==item[4] then item[1][item[2]]=item[3] end
    end
    local function restore(list)
        for i=#list,1,-1 do pcall(undo,list[i]) list[i]=nil end
    end
    local function norm(name) return string.lower(tostring(name or "")):gsub("[^%w]","") end
    local function find(parent,name,deep)
        if parent then return parent:FindFirstChild(name,deep or false) end
    end
    local function first(parent,names,deep)
        if parent then
            for _,name in ipairs(names) do
                local obj=find(parent,name,deep)
                if obj then return obj end
            end
        end
    end
    local function limb(names)
        local p=first(env.skin,names,true) or first(env.char,names)
        if p and p:IsA("BasePart") then return p end
    end
    local function readWeapon()
        local w
        if weapon and weapon.get_active then local ok,result=pcall(weapon.get_active) if ok then w=result end end
        if not w and client.get_weapon then local ok,result=pcall(client.get_weapon) if ok then w=result end end
        if not w and entity and entity.get_player_weapon_name then
            w={name=entity.get_player_weapon_name(env.player)}
        end
        return type(w)=="table" and w or {}
    end
    local function context()
        if not C then C,A,V=CFrame.new,CFrame.Angles,Vector3.new end
        D=render3d or Drawing3D or render.d3d or render._3d
        local e=env
        e.ws=e.ws or game:GetService("Workspace")
        e.player=e.player or game:GetService("Players").LocalPlayer
        e.cam=e.ws.CurrentCamera
        e.view=e.cam and e.cam.CFrame
        e.char=e.player and e.player.Character
        if e.char then
            local hum=e.char:FindFirstChildOfClass("Humanoid")
            if hum and hum.Health<=0 then e.char=nil end
        end
        if e.char~=e.cached or not e.scanAt or e.age>=e.scanAt then
            e.cached=e.char e.scanAt=e.age+.32
            e.skin=find(e.char,"VisualSkin")
            e.head=limb({"Head"})
            e.body=limb({"UpperTorso","Torso","Chest","HumanoidRootPart"})
            if FX.pouch.value then e.hip=limb({"LowerTorso"}) else e.hip=nil end
            if FX.bands.value then
                e.leftAnkle=limb({"LeftLowerLeg","Left Leg","LeftLeg","LeftFoot"})
                e.rightAnkle=limb({"RightLowerLeg","Right Leg","RightLeg","RightFoot"})
            else e.leftAnkle,e.rightAnkle=nil,nil end
        end
        e.first=e.head and e.view and (e.head.Position-e.view.Position).Magnitude<1.12
        if FX.scope.value or FX.grenade.value then
            local success,obj=pcall(readWeapon)
            e.weapon=success and obj or {}
            local w=e.weapon
            if w.name~=e.wname or w.id~=e.wid or w.type~=e.wtype or w.category~=e.wcat or not e.weaponName then
                e.wname,e.wid,e.wtype,e.wcat=w.name,w.id,w.type,w.category
                e.weaponName=norm(w.name)..norm(w.id)..norm(w.type)..norm(w.category)
            end
        end
        e.lite=FX.lite()
        e.trace=trace and (trace.line or trace.trace_line) or client.trace_line
    end
    local function clear(job)
        if job.data then
            if job.clear then
                local ok,msg=pcall(job.clear,job.data)
                if not ok then print("[Frost] "..job.def.name.." cleanup "..tostring(msg)) end
            end
            job.data=nil
        end
    end
    function FX.shutdown()
        for _,job in ipairs(jobs) do clear(job) end
    end
    function FX.step(dt)
        local initialized=false
        env.dt=clamp(dt,.001,.12)
        env.age=env.age+env.dt
        for _,job in ipairs(jobs) do
            local on=job.def.value
            if job.when then on=job.when() end
            if job.def.accessory and not FX.accs.value then on=false end
            if on then
                if not initialized then
                    local ok,msg=pcall(context)
                    if not ok then
                        if not env.warning then print("[Frost] "..tostring(msg)) env.warning=true end
                        FX.shutdown()
                        return
                    end
                    initialized=true
                end
                job.data=job.data or {}
                local ok,msg=pcall(job.run,job.data)
                if not ok then
                    clear(job)
                    job.def.value=false
                    print("[Frost] "..job.def.name.." "..tostring(msg))
                end
            else clear(job) end
        end
    end
    do
        local d=FX.scope
        local red=rgb(255,0,0)
        local shadow=rgb(5,6,12)
        local directions={180,0,270,90}
        local function mark(layer,z)
            local f=Instance.new("Frame")
            f.Name="FrostMark" f.Active=false f.BorderSizePixel=0
            f.BackgroundTransparency=1 f.BackgroundColor3=shadow f.ZIndex=z
            f.Size=xy(1,1) f.Parent=layer
            return f
        end
        local function band(layer,i,z,mode)
            local f=mark(layer,z)
            local ok,grad=pcall(function()
                local a=Instance.new("UIGradient")
                a.Rotation=directions[i]
                local key=NumberSequenceKeypoint and NumberSequenceKeypoint.new
                if key then
                    if mode=="head" then
                        a.Transparency=NumberSequence.new({key(0,0),key(.21,.02),key(.59,.43),key(1,1)})
                    else
                        a.Transparency=NumberSequence.new({key(0,0),key(.2,.08),key(.5,.32),key(.81,.8),key(1,1)})
                    end
                else a.Transparency=NumberSequence.new(0,1) end
                a.Parent=f
                return a
            end)
            return {part=f,grad=ok and grad or nil}
        end
        local function create(s)
            local layer=Instance.new("ScreenGui")
            s.layer=layer
            layer.Name="FrostScope" layer.DisplayOrder=151
            layer.ResetOnSpawn=false layer.IgnoreGuiInset=true layer.Enabled=false
            s.arms={}
            for i=1,4 do
                s.arms[i]={edge=band(layer,i,1,"line"),shaft=band(layer,i,2,"line"),
                    base=band(layer,i,3,"head"),core=band(layer,i,4,"head")}
            end
            s.border=mark(layer,5) s.border.Size=xy(7,7) corners(s.border,4)
            s.border.BackgroundTransparency=.24
            s.point=mark(layer,6) s.point.Size=xy(5,5) corners(s.point,3)
            s.point.BackgroundColor3=red s.point.BackgroundTransparency=0
            layer.Parent=game:GetService("CoreGui")
        end
        local function paint(s,w,h)
            local length,gap,th=opt(d,1),opt(d,2),opt(d,3)
            local tint,fade=FX.color(d),opt(d,4)
            -- При входе растут только внешние концы. Центр и зазор остаются неподвижны.
            local progress=min(1,(s.enter or 0)+env.dt/.17)
            s.enter=progress
            local x,y=floor(w/2),floor(h/2)
            local limit=max(1,min(w-x-1,h-y-1)-gap-2)
            local len=max(1,round(min(length,limit)*(1-.68*(1-progress)^3)))
            if s.layer and s.layer.Enabled and s.w==w and s.h==h and s.len==len and s.gap==gap
                and s.th==th and s.tint==tint and s.fade==fade then return end
            local tip=min(len,max(8,round(len*.235)))
            local hair=th>=5 and 2 or 1
            local function strip(i,band,n,width,offset,col,alpha)
                local left,top,dx,dy
                local half=floor(width*.5)
                local dist=gap+offset
                if i==1 then left,top,dx,dy=x-dist-n,y-half,n,width
                elseif i==2 then left,top,dx,dy=x+dist+1,y-half,n,width
                elseif i==3 then left,top,dx,dy=x-half,y-dist-n,width,n
                else left,top,dx,dy=x-half,y+dist+1,width,n end
                if band then
                    local part=band.part
                    part.Size=xy(dx,dy) part.Position=xy(left,top)
                    part.BackgroundColor3=col part.BackgroundTransparency=alpha
                    if band.grad then band.grad.Enabled=fade end
                else
                    render.rect_filled(left,top,dx,dy,col,0,46)
                end
            end
            if s.layer then
                for i,arm in ipairs(s.arms) do
                    strip(i,arm.edge,len,hair+2,0,shadow,.49)
                    strip(i,arm.shaft,len,hair,0,tint,.04)
                    local wide=th>hair
                    arm.base.part.Visible=wide arm.core.part.Visible=wide
                    if wide then
                        strip(i,arm.base,tip,th+2,0,shadow,.43)
                        strip(i,arm.core,tip,th,0,tint,0)
                    end
                end
                s.border.Position=xy(x-3,y-3) s.point.Position=xy(x-2,y-2)
                s.layer.Enabled=true
                s.w,s.h,s.len,s.gap,s.th,s.tint,s.fade=w,h,len,gap,th,tint,fade
            elseif render.rect_filled then
                for i=1,4 do
                    strip(i,nil,len,hair,0,tint,0)
                    if th>hair then strip(i,nil,tip,th,0,tint,0) end
                end
                render.rect_filled(x-2,y-2,5,5,red,2,47)
            end
        end
        local function unmask(s)
            if s.stock and s.stockChanged then
                pcall(function() if s.stock.Enabled==false then s.stock.Enabled=true end end)
            end
            s.stock,s.stockChanged=nil,nil
        end
        local function release(s)
            unmask(s)
            if s.event then pcall(function() s.event:Disconnect() end) end
            if s.hidden then restore(s.hidden) end
            s.pg,s.event,s.queue,s.seen,s.watch,s.hidden=nil,nil,nil,nil,nil,nil
        end
        local function clear(s)
            release(s)
            dispose(s.layer)
        end
        local function inspect(s,obj,parent)
            if obj==gui or obj==s.layer or obj.Name=="RubyMenu" or obj.Name=="FrostScope" then return end
            local name=norm(obj.Name)
            if name:find("mask") or name:find("vignette") or name:find("blur") then return end
            local tagged=parent or name:find("scope") or name:find("crosshair") or
                name:find("reticle") or name:find("sniper") or name:find("zoom")
            if obj:IsA("GuiObject") or obj:IsA("Frame") or obj:IsA("ImageLabel") then
                local size=obj.AbsoluteSize
                if size then
                    local a,b=size.X,size.Y
                    local along=max(a,b)
                    local thin=min(a,b)
                    local small=thin<=max(10,s.hudH*.011) and along>0
                    local isCross=name=="crosshair" or name=="reticle" or name=="scopecrosshair" or name=="scopelines"
                    local match=isCross and (along<.5*min(s.hudW,s.hudH) or obj:IsA("ImageLabel"))
                    if small and not match then
                        local pos=obj.AbsolutePosition
                        local dx,dy=9999,9999
                        if pos then dx=abs(pos.X+a*.5-s.hudW*.5) dy=abs(pos.Y+b*.5-s.hudH*.5) end
                        local range=min(s.hudW,s.hudH)*.48
                        local onAxis=(dy<5 and dx<range+a*.5) or (dx<5 and dy<range+b*.5)
                        if tagged then
                            match=onAxis or name=="top" or name=="bottom" or name=="left" or name=="right" or name=="up" or
                                name=="down" or name=="line" or name=="horizontal" or name=="vertical" or name=="cross" or name=="dot"
                        elseif onAxis and (obj:IsA("Frame") or obj:IsA("ImageLabel")) then
                            local color=obj:IsA("Frame") and obj.BackgroundColor3 or obj.ImageColor3
                            local white=color and min(color.R,color.G,color.B)>.79
                            local tick=along<=15 and thin<=9 and (dx>8 or dy>8)
                            local axis=(a>b*3 and dy<=3) or (b>a*3 and dx<=3)
                            match=white and (tick or axis)
                        end
                    end
                    if match and not s.seen[obj] then
                        s.seen[obj]=true
                        s.watch[#s.watch+1]=obj
                        return
                    end
                end
            end
            if obj:IsA("ScreenGui") or obj:IsA("GuiObject") or obj:IsA("Frame") or obj:IsA("Folder") or obj:IsA("ImageLabel") then
                for _,child in ipairs(obj:GetChildren()) do
                    s.queue[#s.queue+1]={child,tagged}
                end
            end
        end
        local function hide(s,sx,sy)
            if not opt(d,5) then if s.pg then release(s) end return end
            if not s.pg then
                s.pg=find(env.player,"PlayerGui") or env.player:FindFirstChildOfClass("PlayerGui")
                if not s.pg then return end
                s.seen,s.hidden,s.watch,s.refresh={},{},{},0
                pcall(function()
                    s.event=s.pg.DescendantAdded:Connect(function(o)
                        if o:IsA("GuiObject") then s.refresh=0 end
                    end)
                end)
            end
            -- В игре линии разброса принадлежат отдельному ScreenGui.
            -- Пока включён зум, их расстояние и положение не имеют значения.
            local stock=find(s.pg,"CrosshairHUD")
            if stock~=s.stock then unmask(s) s.stock=stock s.refresh=0 s.queue=nil end
            if stock and prop(stock,"Enabled")~=nil then
                if stock.Enabled then
                    stock.Enabled=false
                    s.stockChanged=true
                end
            end
            if not s.queue and (s.refresh<=env.age or s.hudW~=sx or s.hudH~=sy) then
                s.hudW,s.hudH=sx,sy
                s.queue={} s.n=1
                for _,o in ipairs(s.pg:GetChildren()) do
                    if o~=gui and o~=s.layer and o~=s.stock then s.queue[#s.queue+1]={o,false} end
                end
                s.refresh=env.age+(s.event and 5 or 1.65)
            end
            if s.queue then
                for i=1,84 do
                    local pair=s.queue[s.n]
                    if not pair then s.queue=nil break end
                    s.n=s.n+1
                    inspect(s,pair[1],pair[2])
                end
            end
            for i,obj in ipairs(s.watch) do
                if obj.Parent and obj.Visible then
                    if s.seen[obj]==true then change(s.hidden,obj,"Visible",false) s.seen[obj]=2
                    else obj.Visible=false end
                end
            end
        end
        effect(d,function(s)
            local w=env.weapon
            local level=tonumber(w.scope_level) or 0
            if level<1 and weapon and weapon.get_scope_level then level=tonumber(weapon.get_scope_level()) or 0 end
            local scoped=level>0 or w.is_scoped==true or (weapon and weapon.is_scoped and weapon.is_scoped())
            if not scoped or not env.char then
                if s.pg then release(s) end
                if s.layer and s.layer.Enabled then s.layer.Enabled=false end
                s.level=nil s.enter=0 return
            end
            if s.pg and (s.player~=env.player or env.age>=(s.playerAt or 0)) then
                local pg=find(env.player,"PlayerGui")
                if pg and pg~=s.pg then release(s) end
                s.player=env.player s.playerAt=env.age+.45
            end
            if s.level~=level then s.level=level s.refresh=0 s.queue=nil end
            local sx,sy=render.screen_size()
            if not sx or sx<1 or sy<1 then return end
            if not s.layer and not s.basic then
                if not pcall(create,s) then dispose(s.layer) s.layer=nil s.basic=true end
            end
            paint(s,sx,sy)
            if not s.retry or s.retry<env.age then
                local ok=pcall(hide,s,sx,sy)
                if not ok then release(s) s.retry=env.age+1 end
            end
        end,clear)
    end
    -- Маркеры прогноза рисуются поверх геометрии, включая участки после отскоков.
    do
        local d=FX.grenade
        -- Траектория и окружность используют разные буферы. Радиус задан в единицах карты.
        local function hide(s)
            for i=1,s.used or 0 do s.lines[i].Visible=false end
            for i=1,s.rimUsed or 0 do s.rim[i].Visible=false end
            s.rimUsed=0
            s.used=0
        end
        local function release(obj)
            if not obj then return end
            pcall(function() obj.Visible=false end)
            if not pcall(function() obj:Remove() end) then dispose(obj) end
        end
        local function dropDrawings(s)
            for _,line in ipairs(s.lines or {}) do release(line) end
            for _,line in ipairs(s.rim or {}) do release(line) end
            s.lines,s.rim,s.used,s.rimUsed=nil,nil,0,0
        end
        local function stop(s)
            dropDrawings(s)
            s.path,s.center,s.curve,s.params,s.char=nil,nil,nil,nil,nil
        end
        local function allocate(s)
            s.lines={} s.used=0
            for i=1,39 do
                local line=Drawing.new("Line")
                s.lines[i]=line
                line.Visible=false line.Thickness=2
            end
            s.rim={} s.rimUsed=0
        end
        local function resample(s)
            local path=s.path
            local dist=s.dist or {}
            s.dist=dist dist[1]=0
            for i=2,#path do dist[i]=dist[i-1]+(path[i]-path[i-1]).Magnitude end
            local curve=s.curve or {}
            s.curve=curve
            curve[1]=path[1] curve[40]=path[#path]
            local j=2
            for i=2,39 do
                local at=dist[#path]*(i-1)/39
                while j<#path and dist[j]<at do j=j+1 end
                local span=dist[j]-dist[j-1]
                local t=span>1e-6 and (at-dist[j-1])/span or 0
                curve[i]=path[j-1]+(path[j]-path[j-1])*t
            end
        end
        local function project(pt,eye,dir)
            if (pt-eye):Dot(dir)<.2 then return end
            local x,y=render.world_to_screen(pt)
            if type(x)=="number" and type(y)=="number" and abs(x)<1e6 and abs(y)<1e6 then return x,y end
        end
        local function draw(s,color,fire)
            local cf=env.view
            local eye,dir=cf.Position,cf.LookVector
            local x,y=project(s.curve[1],eye,dir)
            local used=0
            for i=2,40 do
                local a,b=project(s.curve[i],eye,dir)
                if x and a and (x~=a or y~=b) then
                    used=used+1
                    local line=s.lines[used]
                    line.Color=color
                    if line.SetCoords then line:SetCoords(x,y,a,b,true)
                    else
                        line.From=Vector2.new(x,y) line.To=Vector2.new(a,b)
                        line.Visible=true
                    end
                end
                x,y=a,b
            end
            for i=used+1,s.used do s.lines[i].Visible=false end
            s.used=used
            -- Если нет render3d.ring, проецируем окружность с учётом наклона пола.
            local radius=opt(d,fire and 5 or 4)
            local n=s.normal
            local flat=not n or n.Y>.998 or n.Y<.35
            if flat and D and D.ring and pcall(D.ring,s.center,radius,.115,color,.035,true,6) then
                for i=1,s.rimUsed do s.rim[i].Visible=false end
                s.rimUsed=0
                return
            end
            local seg=env.lite and 32 or 56
            local U,VV=V(1,0,0),V(0,0,1)
            if not flat then
                U=V(n.Y,-n.X,0) U=U/max(.001,U.Magnitude)
                VV=V(-n.Z*U.Y,n.Z*U.X,n.X*U.Y-n.Y*U.X)
            end
            local k=0
            local x0,y0=project(s.center+U*radius,eye,dir)
            for i=1,seg do
                local angle=2*pi*i/seg
                local pt=s.center+U*(cos(angle)*radius)+VV*(sin(angle)*radius)
                local x1,y1=project(pt,eye,dir)
                if x0 and x1 then
                    k=k+1
                    local l=s.rim[k]
                    if not l then
                        l=Drawing.new("Line") s.rim[k]=l l.Thickness=1.8
                    end
                    l.Color=color
                    if l.SetCoords then l:SetCoords(x0,y0,x1,y1,true)
                    else l.From=Vector2.new(x0,y0) l.To=Vector2.new(x1,y1) l.Visible=true end
                end
                x0,y0=x1,y1
            end
            for i=k+1,s.rimUsed do s.rim[i].Visible=false end
            s.rimUsed=k
        end
        -- Профиль из финального блока __ghInstall файла sneg. Входные данные только игрового мира.
        local function launchState()
            local camera=env.view
            local eye
            if client.eye_position then
                local ok,x,y,z=pcall(client.eye_position)
                if ok and x then
                    if type(x)=="number" and type(y)=="number" and type(z)=="number" then eye=V(x,y,z)
                    elseif type(x)~="number" and prop(x,"X") then eye=x end
                end
            end
            eye=eye or (env.head and env.head.Position+V(0,.5,0)) or (env.body and env.body.Position) or camera.Position
            local f=camera.LookVector
            local elevation=math.deg(math.asin(clamp(f.Y,-1,1)))
            local pitch=math.rad(clamp(elevation+(90-abs(elevation))*.13333333,-89,89))
            local flat=V(f.X,0,f.Z)
            flat=flat.Magnitude>.001 and flat/flat.Magnitude or V(0,0,-1)
            local heading=flat*cos(pitch)+V(0,sin(pitch),0)
            local velocity=V(0,0,0)
            if movement and movement.get_velocity then
                local ok,v=pcall(movement.get_velocity)
                if ok and v and prop(v,"Magnitude") then velocity=v end
            end
            if velocity.Magnitude>15 then velocity=velocity*(15/velocity.Magnitude) end
            local speed=62
            if not opened and input.is_held(2) then speed=input.is_held(1) and 48 or 35 end
            return eye+heading*1.25-V(0,.2,0),heading*speed+velocity*1.25
        end
        local function ray(s,p,delta)
            if s.params then
                local ok,hit=pcall(function() return env.ws:Raycast(p,delta,s.params) end)
                if ok then
                    if hit then return hit.Position,hit.Normal or V(0,1,0) end
                    return
                end
                s.params=nil
            end
            if not env.trace then error("No map raycast") end
            local fraction,_,point,n=env.trace(p,p+delta)
            if fraction and fraction<1 then return point or p+delta*fraction,n or V(0,1,0) end
        end
        local function predict(s,fire,origin,velocity)
            local dt=1/64
            local grav=V(0,-23.48*dt,0)
            local steps=fire and 128 or 116
            local path={origin}
            local p,v=origin,velocity
            for i=1,steps do
                v=(v+grav)*(1-.04*dt)
                local step=v*dt
                local length=step.Magnitude
                local hit,n=ray(s,p,length>.0001 and step*(1+.35/length) or step)
                if hit then
                    path[#path+1]=hit
                    if fire and n.Y>=.65 then break end
                    p=hit+n*.35
                    local proj=v:Dot(n)
                    if proj<0 then
                        v=v*.65-n*(proj*1.1)
                        if not fire and n.Y>=.7 and v:Dot(v)<3.24 then
                            if v:Dot(v)<.36 then break end
                            v=(v-n*v:Dot(n))*.30
                        end
                    end
                else
                    p=p+step
                    path[#path+1]=p
                end
                if #path>=120 then break end
            end
            local land=path[#path]
            local gp,n=ray(s,land+V(0,3,0),V(0,-500,0))
            s.path=path
            s.normal=n
            s.center=gp and (gp+n*.05) or land
            s.origin,s.velocity=origin,velocity
        end
        effect(d,function(s)
            local name=env.weaponName
            local fire=name:find("molot") or name:find("incend") or name:find("firebomb") or name:find("molik")
            local he=name:find("grenade") or name:find("frag") or name:find("highexp") or
                name:find("nade") or name:find("decoy") or name:find("flash") or name:find("smoke")
                or norm(env.weapon.name)=="he" or norm(env.weapon.id)=="he"
            if s.lines and not render.world_to_screen then hide(s) end
            if not (fire or he) or not env.view or not env.char then
                if s.path then hide(s) s.path=nil end
                return
            end
            if s.char~=env.char or s.camera~=env.cam then
                s.char,s.camera=env.char,env.cam s.params=nil s.path=nil
                pcall(function()
                    local params=RaycastParams.new()
                    params.FilterType=Enum.RaycastFilterType.Exclude
                    params.FilterDescendantsInstances={env.char,env.cam}
                    pcall(function() params.RespectCanCollide=true end)
                    s.params=params
                end)
            end
            if not s.path or s.name~=name or env.age-s.last>=.03 then
                local origin,velocity=launchState()
                if not s.path or s.name~=name or env.age-s.last>.12 or
                    (origin-s.origin).Magnitude>.02 or (velocity-s.velocity).Magnitude>.1 then
                    predict(s,fire,origin,velocity)
                    resample(s)
                    s.last,s.name=env.age,name
                end
            end
            local col=FX.color(d)
            if not s.basic and Drawing and Drawing.new and render.world_to_screen then
                local ready=s.lines or pcall(allocate,s)
                if ready and pcall(draw,s,col,fire) then return end
                dropDrawings(s)
                s.basic=true
            end
            if D and D.line then
                for i=2,40 do D.line(s.curve[i-1],s.curve[i],col,2,0,true,5) end
                local radius=opt(d,fire and 5 or 4)
                if D.ring then D.ring(s.center,radius,.115,col,.035,true,6)
                else
                    local last=s.center+V(radius,0,0)
                    for i=1,48 do
                        local a=i*pi/24
                        local p=s.center+V(cos(a)*radius,0,sin(a)*radius)
                        D.line(last,p,col,1.8,.04,true,6) last=p
                    end
                end
            end
        end,stop)
    end
    -- Изменения окружения обратимы. Очередь обходится порциями, отдельно от кадров отрисовки.
    do
        local winter,perf=FX.winter,FX.perf
        local function paintTerrain(s)
            local terrain=prop(env.ws,"Terrain")
            if not terrain then return end
            s.terrain={}
            for _,name in ipairs({"Grass","Ground","LeafyGrass","Mud","Sand","Rock","Asphalt","Slate","Pavement","Concrete","Sandstone","Limestone"}) do
                pcall(function()
                    local mat=Enum.Material[name]
                    local old=terrain:GetMaterialColor(mat)
                    local tint=mix(old,snow,.91)
                    terrain:SetMaterialColor(mat,tint)
                    s.terrain[#s.terrain+1]={terrain,mat,old,terrain:GetMaterialColor(mat)}
                end)
            end
        end
        local function reset(s)
            if s.added then pcall(function() s.added:Disconnect() end) end
            dispose(s.grade)
            if s.writes then restore(s.writes) end
            for _,row in ipairs(s.terrain or {}) do
                pcall(function()
                    if row[1]:GetMaterialColor(row[2])==row[4] then row[1]:SetMaterialColor(row[2],row[3]) end
                end)
            end
            for key in pairs(s) do s[key]=nil end
        end
        -- На больших локациях возврат исходных свойств тоже распределён по кадрам.
        local function unwind(s)
            if not s.writes or #s.writes<=96 then reset(s) return true end
            s.reverting=true
            local list=s.writes
            for j=#list,#list-95,-1 do pcall(undo,list[j]) list[j]=nil end
            return false
        end
        local function lighting(s)
            local ok,light=pcall(function() return game:GetService("Lighting") end)
            if not ok or not light then return end
            if s.shadows then change(s.writes,light,"GlobalShadows",false) end
            if not s.cold then return end
            change(s.writes,light,"OutdoorAmbient",hex("ADBDD7"))
            change(s.writes,light,"FogColor",hex("D4E4F5"))
            local far=prop(light,"FogEnd")
            if far and far>520 then change(s.writes,light,"FogEnd",520) end
            pcall(function()
                local grade=Instance.new("ColorCorrectionEffect")
                s.grade=grade
                grade.Name="FrostWinter"
                grade.Saturation=-.18
                grade.Brightness=.018
                grade.Contrast=.03
                grade.TintColor=hex("E6F3FF")
                grade.Parent=light
            end)
        end
        local blocked={players=true,characters=true,playercharacters=true,viewmodel=true,
            viewmodels=true,arms=true,tools=true,camera=true,ragdolls=true,hitboxes=true,ignore=true,
            visualskin=true,weapons=true,items=true,grenades=true,spawns=true,clips=true,collisions=true,
            triggers=true,smokes=true,effects=true,projectiles=true}
        local decoration={decor=true,decoration=true,decorations=true,props=true,foliage=true,
            foliageprops=true,smallprops=true,grass=true,leaves=true,clutter=true,detail=true,details=true}
        local function decorName(n)
            return decoration[n] or n:find("flower") or n:find("pebble") or n:find("litter")
                or n:find("bush") or n:find("tuft") or n:find("debris")
        end
        local function surface(s,obj,n,deco)
            if not obj.Anchored or obj.Transparency>.60 then return end
            local size=obj.Size
            local width=max(size.X,size.Z)
            if deco and s.props and not obj.CanCollide and max(width,size.Y)<4.5 then
                change(s.writes,obj,"LocalTransparencyModifier",1)
                return
            end
            if not s.cover or n:find("glass") or n:find("water") or n:find("window")
                or n:find("sign") or n:find("lamp") or n:find("lightbulb") then return end
            local mat=obj.Material
            if mat==Enum.Material.Neon or mat==Enum.Material.Glass or mat==Enum.Material.ForceField
                or mat==Enum.Material.Ice then return end
            local cf=obj.CFrame
            local up=cf.UpVector
            local flat=up and math.abs(up.Y)>.68 and size.Y<width*.47 and size.X*size.Z>4
            local ground=n:find("ground") or n:find("road") or n:find("snow") or n:find("roof")
                or n:find("grass") or n:find("pavement") or n:find("floor") or n:find("rock")
            local f=.5+.5*sin(cf.Position.X*.12+cf.Position.Z*.06)
            local tint=mix(hex("C5D8E9"),snow,.35+.55*f)
            local snowcap=flat or ground or mat==Enum.Material.Snow
            if not snowcap then tint=mix(obj.Color,mix(hex("B4CADE"),snow,.56+.21*f),.90) end
            if obj:IsA("MeshPart") then change(s.writes,obj,"TextureID","") end
            if obj:IsA("UnionOperation") then change(s.writes,obj,"UsePartColor",true) end
            change(s.writes,obj,"MaterialVariant","")
            change(s.writes,obj,"Material",snowcap and Enum.Material.Snow or Enum.Material.Concrete or mat)
            change(s.writes,obj,"Color",tint)
            if s.drifts and flat and #s.mounds<6 then
                local half=math.min(size.X,size.Z)*.5
                local r=clamp(half*.24,.13,.47)
                local side=f>.5 and 1 or -1
                local corner=cf*V((size.X*.5-r)*side,size.Y*.5-r*.48,size.Z*.5-r)
                s.mounds[#s.mounds+1]={corner,r,tint}
            end
            return true
        end
        local function queue(s,parent,deco)
            local children=parent:GetChildren()
            if #children>0 then
                s.jobs[#s.jobs+1]={children,1,deco}
            end
        end
        local function coating(s,o,n)
            if s.seen[o] or n:find("sign") or n:find("label") or n:find("marker") or n:find("logo")
                or n:find("arrow") or n:find("number") or n:find("poster") then return end
            if o:IsA("Texture") or o:IsA("Decal") then
                change(s.writes,o,"Transparency",1)
            elseif o:IsA("SpecialMesh") then
                change(s.writes,o,"TextureId","")
            elseif o:IsA("SurfaceAppearance") then
                change(s.writes,o,"ColorMap","")
                change(s.writes,o,"Color",snow)
            else return end
            s.seen[o]=true
        end
        local function visit(s,o,deco)
            if not o.Parent or o==env.char or o==env.cam then return end
            local n=norm(o.Name)
            if not s.cover and (n:find("snow") or n:find("flake") or n:find("blizzard")) then return end
            if blocked[n] or n:sub(1,5)=="frost" or n:find("viewmodel") or n:find("grenade")
                or n:find("molot") or n:find("smoke") or n:find("bomb") or o:IsA("Tool") or o:IsA("Accessory") then return end
            if s.containers[o] or s.seen[o] and s.added then return end
            local ornamental=deco or s.containers[o.Parent]==2 or decorName(n)
            if o:IsA("Model") or o:IsA("Folder") or o:IsA("WorldModel") or o:IsA("Configuration") then
                if o:IsA("Model") and (o:FindFirstChildOfClass("Humanoid") or find(o,"HumanoidRootPart")) then return end
                if s.added then s.containers[o]=ornamental and 2 or 1 end
                queue(s,o,ornamental)
            elseif o:IsA("BasePart") and not o:IsA("Terrain") then
                if not s.seen[o] and o.Anchored and o.Transparency<=.6 then
                    s.seen[o]=surface(s,o,n,ornamental) and 2 or 1
                end
                if o.Anchored and (s.particles or s.seen[o]==2) then queue(s,o,ornamental) end
            elseif o:IsA("Attachment") and s.particles then
                queue(s,o,ornamental)
            elseif s.particles and (o:IsA("ParticleEmitter") or o:IsA("Sparkles")) then
                if not s.seen[o] then change(s.writes,o,"Enabled",false) s.seen[o]=true end
            elseif s.cover and s.seen[o.Parent]==2 then
                coating(s,o,n)
            end
        end
        local function scan(s)
            if not (s.cover or s.props or s.particles) then return end
            if not s.jobs and s.delta and #s.delta>0 then
                s.jobs={{s.delta,1,false}} s.index=1
                s.delta={}
            end
            if not s.jobs then
                if s.next and (s.added or s.next>env.age) then return end
                s.jobs={} s.index=1
                queue(s,env.ws,false)
            end
            local budget=env.lite and 12 or 22
            if s.cover and s.warm and env.age<s.warm then budget=env.lite and 20 or 32 end
            if winter.value and perf.value then budget=max(5,floor(budget*.6)) end
            if env.dt>.024 then budget=max(4,floor(budget*.55)) end
            for iter=1,budget do
                local job=s.jobs[s.index]
                if not job then s.jobs=nil s.next=env.age+15 break end
                local obj=job[1][job[2]]
                job[2]=job[2]+1
                if job[2]>#job[1] then s.jobs[s.index]=false s.index=s.index+1 end
                if obj then pcall(visit,s,obj,job[3]) end
            end
        end
        -- Terrain and performance have separate journals. Neither may undo the other's changes.
        local function worldLayer(def)
            local active=false
            local isSnow=def==winter
            local function stop(s) active=false reset(s) end
            effect(def,function(s)
            local cover=isSnow and opt(winter,3)
            local cold=isSnow and opt(winter,4)
            local drifts=cover and opt(winter,5)
            local particles=not isSnow and opt(perf,2)
            local props=not isSnow and opt(perf,3)
            local shadows=not isSnow and opt(perf,4)
            if not def.value or s.reverting or not s.writes or s.cover~=cover or s.cold~=cold or s.drifts~=drifts
                or s.particles~=particles or s.props~=props or s.shadows~=shadows then
                if not unwind(s) then return end
                active=false
                if not def.value then return end
                s.writes,s.mounds,s.seen={},{},{}
                s.cover,s.cold,s.drifts,s.particles,s.props,s.shadows=cover,cold,drifts,particles,props,shadows
                s.noScan=not (cover or props or particles)
                s.containers,s.delta={},{}
                s.containers[env.ws]=1
                if not s.noScan then pcall(function()
                    s.added=env.ws.DescendantAdded:Connect(function(o)
                        local parent=o.Parent
                        if not parent or s.reverting or not s.containers then return end
                        -- Новое поддерево попадёт в очередь только через его верхний узел.
                        if (s.containers[parent] or s.seen[parent]) and o.Name:sub(1,5)~="Frost" then
                            s.delta[#s.delta+1]=o
                        end
                    end)
                end) end
                active=true
                lighting(s)
                if s.cover then paintTerrain(s) s.warm=env.age+.45 end
            end
            if not s.noScan and (s.jobs or not s.next or #s.delta>0 or (not s.added and env.age>=s.next)) then
                local ok=pcall(scan,s)
                if not ok then
                    s.noScan=true
                    print("[Frost] Map surfaces unavailable. Keeping lighting and snowfall.")
                end
            end
            if s.grade and s.lightColor~=FX.color(winter) then
                s.lightColor=FX.color(winter)
                s.grade.TintColor=mix(hex("E6F3FF"),s.lightColor,.17)
            end
            if D and env.view and s.drifts then
                local pos=env.view.Position
                for i=1,min(#s.mounds,env.lite and 2 or 6) do
                    local drift=s.mounds[i]
                    local p,r=drift[1],drift[2]
                    if (p-pos).Magnitude<48 then
                        D.sphere(p,r,drift[3],0,false,1)
                    end
                end
            end
            end,stop,function() return def.value or active end)
        end
        worldLayer(winter)
        worldLayer(perf)
        local function rnd(s)
            s.seed=(s.seed*16807)%2147483647
            return s.seed/2147483647
        end
        local function snowfall(s)
            if not env.view or not D or opt(winter,1)==0 then return end
            local amount=max(1,round(22*opt(winter,1)/100))
            local cam=env.view.Position
            local front=env.view.LookVector
            local center=cam+V(front.X*7,0,front.Z*7)
            local wind=opt(winter,2)/100
            s.seed=s.seed or 947
            s.flakes=s.flakes or {}
            local dt=env.dt
            if not s.pos or (s.pos-cam).Magnitude>42 then s.flakes={} s.ready=false end
            if s.count and s.count>amount then for i=amount+1,s.count do s.flakes[i]=nil end end
            s.count=amount
            s.pos=cam
            local spawned=0
            local burst=not s.ready and (env.lite and 10 or 24) or (env.lite and 1 or 2)
            for i=1,amount do
                local f=s.flakes[i]
                if f then
                    local age=f.phase+env.age
                    f.y=f.y-dt*f.v
                    f.x=f.x+dt*(wind*(1.85+cos(age*.84))+.39*sin(age*1.35))
                    f.z=f.z+dt*(.31*sin(age*1.72)-wind*.6)
                    if f.y<f.floor or f.y<cam.Y-10 or math.abs(f.x-center.X)>23 or math.abs(f.z-center.Z)>23
                        or f.y>cam.Y+21 then s.flakes[i]=nil f=nil end
                end
                if not f and spawned<burst then
                    spawned=spawned+1
                    local x=center.X+(rnd(s)-.5)*39
                    local z=center.Z+(rnd(s)-.5)*39
                    local hi,lo=cam.Y+16,cam.Y-10
                    if env.trace then
                        local frac,_,hit=env.trace(V(x,hi,z),V(x,lo,z))
                        if hit and frac and frac<1 then lo=hit.Y+.04 end
                    end
                    if hi>lo+.1 then
                        local y=s.ready and hi-rnd(s)*2 or lo+rnd(s)*(hi-lo)
                        f={x=x,y=y,z=z,floor=lo,v=3.1+rnd(s)*4.2,phase=rnd(s)*6.28,r=.018+.044*rnd(s)}
                        s.flakes[i]=f
                    end
                end
                if f then
                    local p=V(f.x,f.y,f.z)
                    local rel=p-cam
                    local dist=rel.Magnitude
                    if dist>.63 and rel:Dot(front)>.08*dist then
                        local a=clamp(.05+.16*(1+sin(f.phase+env.age*1.9))+(dist-15)*.024,.07,.87)
                        D.sphere(p,f.r,FX.color(winter),a,false,2)
                    end
                end
            end
            s.ready=s.flakes[amount]~=nil
        end
        -- Нативный снег. Одна невидимая опора вместо отдельного вызова отрисовки на каждую снежинку.
        local function startWeather(s)
            local base=Instance.new("Part")
            s.anchor=base base.Name="FrostFlakes" base.Anchored=true
            base.CanCollide=false base.CanTouch=false base.CanQuery=false base.CastShadow=false base.Transparency=1
            base.Size=V(38,.1,38)
            local e=Instance.new("ParticleEmitter")
            s.emitter=e e.Name="FrostSnow" e.Parent=base e.Enabled=false
            e.Texture="rbxasset://textures/particles/smoke_main.dds"
            e.EmissionDirection=Enum.NormalId.Bottom
            e.Speed=NumberRange.new(4.5,6.8) e.Lifetime=NumberRange.new(2.6,4)
            e.SpreadAngle=Vector2.new(8,8)
            e.LightInfluence=.08 e.LightEmission=.19
            e.Size=NumberSequence.new(.155,.105)
            pcall(function()
                e.Rotation=NumberRange.new(-145,145)
                e.RotSpeed=NumberRange.new(-41,41)
                e.Size=NumberSequence.new({NumberSequenceKeypoint.new(0,.094,.035),
                    NumberSequenceKeypoint.new(.39,.152,.069),NumberSequenceKeypoint.new(1,.088,.034)})
            end)
            e.Transparency=NumberSequence.new({NumberSequenceKeypoint.new(0,1),NumberSequenceKeypoint.new(.11,.07),
                NumberSequenceKeypoint.new(.8,.19),NumberSequenceKeypoint.new(1,1)})
            base.Parent=env.ws
        end
        local function stopWeather(s)
            dispose(s.emitter) dispose(s.anchor)
            s.anchor,s.emitter=nil,nil
        end
        local function weather(s)
            if not env.view or opt(winter,1)==0 then
                s.started=nil s.update=nil
                if s.emitter and s.emitter.Enabled then s.emitter.Enabled=false pcall(function() s.emitter:Clear() end) end
                return
            end
            if s.emitter and (s.emitter.Parent~=s.anchor or not s.anchor.Parent) then
                stopWeather(s) s.started=nil s.update=nil
            end
            if s.simple then snowfall(s) return end
            if s.bridge and env.age<s.bridge and s.started then snowfall(s) end
            if s.update and env.age<s.update then return end
            s.update=env.age+(env.lite and .16 or .095)
            if not s.emitter and not pcall(startWeather,s) then
                stopWeather(s) s.simple=true snowfall(s) return
            end
            local cam,f=env.view.Position,env.view.LookVector
            local emitter=s.emitter
            local tint=FX.color(winter)
            if tint~=s.tint then s.tint=tint emitter.Color=ColorSequence.new(tint,tint) end
            local rate=max(1,round(opt(winter,1)*.55))
            if s.rate~=rate then s.rate=rate emitter.Rate=rate end
            local wind=opt(winter,2)
            if s.wind~=wind then s.wind=wind emitter.Acceleration=V(wind*.019,-.38,-wind*.009) end
            local open=true
            if env.trace then
                local ok,fraction=pcall(env.trace,cam,cam+V(0,12,0))
                open=not ok or type(fraction)~="number" or fraction>=1
            end
            if emitter.Enabled~=open then emitter.Enabled=open end
            if not open then s.started=nil s.bridge=nil return end
            if s.cam and (s.cam-cam).Magnitude>42 then
                s.started=nil pcall(function() emitter:Clear() end)
            end
            if not s.started then
                -- Сначала распределяем снег вокруг камеры, затем поддерживаем поток сверху.
                s.started=true
                s.anchor.Size=V(38,18,38)
                s.anchor.CFrame=C(cam.X+f.X*9,cam.Y+1.5,cam.Z+f.Z*9)
                local ok=pcall(function() emitter:Emit(clamp(round(rate*1.7),1,155)) end)
                s.anchor.Size=V(38,.1,38)
                s.bridge=env.age+(ok and .34 or 1.8)
                snowfall(s)
            end
            s.cam=cam
            s.anchor.CFrame=C(cam.X+f.X*9-wind*.026,cam.Y+10,cam.Z+f.Z*9)
        end
        effect(winter,weather,stopWeather)
    end
    -- Геометрия всех аксессуаров собирается один раз при включении или смене стиля.
    local function clearRig(s)
        if s.writes then restore(s.writes) end
        dispose(s.model) dispose(s.mesh)
        for k in pairs(s) do s[k]=nil end
    end
    local function startRig(s,key,subject)
        clearRig(s)
        s.key,s.subject=key,subject
        s.model=Instance.new("Model")
        s.model.Name="Frost"..key:sub(1,12)
        s.parts,s.links,s.poses,s.writes={},{},{},{}
        s.bulk=true
    end
    -- Local accessories follow existing body parts without modifying the avatar's joints.
    do
        local function mount(d)
            effect(d,function(s)
                local a,b
                if d==FX.visor then a=env.head
                elseif d==FX.pouch then a=env.hip or env.body
                else a,b=env.leftAnkle,env.rightAnkle end
                if not a or (d==FX.bands and not b) or env.first then
                    if s.model and s.visible then s.model.Parent=nil s.visible=false end
                    return
                end
                local scale=opt(d,1)*.01
                if s.subject~=a or s.other~=b or s.scale~=scale or s.size~=a.Size then
                    startRig(s,d.id,a)
                    s.scale,s.size,s.other=scale,a.Size,b
                    s.tones={} s.bones={}
                    local function part(bone,at,size,tone,tilt)
                        local obj=Instance.new("Part")
                        obj.Name=d.id obj.Anchored=true obj.CanCollide=false obj.CanQuery=false
                        obj.CastShadow=false obj.CanTouch=false obj.Size=size
                        obj.Parent=s.model
                        local i=#s.parts+1
                        s.parts[i]=obj s.links[i]=tilt and at*tilt or at s.tones[i]=tone s.bones[i]=bone
                    end
                    if d==FX.visor then
                        local width=clamp(a.Size.X,.92,1.42)*scale
                        local z=-a.Size.Z*.5-.035
                        part(a,C(0,.085,z),V(width,.255*scale,.09),0)
                        part(a,C(0,.09,z-.05),V(width*.91,.15*scale,.03),1)
                        part(a,C(-width*.22,.127,z-.072),V(width*.27,.026,.02),2)
                        for _,sign in ipairs({-1,1}) do
                            part(a,C(sign*width*.477,.085,z+.22),V(.07,.16,.48),0)
                        end
                    elseif d==FX.pouch then
                        local x=a.Size.X*.5+.115*scale
                        local y=env.hip and 0 or -a.Size.Y*.38
                        part(a,C(x,y,0),V(.32,.54,.67)*scale,0)
                        part(a,C(x+.165*scale,y+.08*scale,0),V(.05,.29,.61)*scale,1)
                        part(a,C(x+.21*scale,y-.055*scale,0),V(.06,.14,.14)*scale,2)
                        for _,sign in ipairs({-1,1}) do
                            part(a,C(x,y+.28*scale,sign*.205*scale),V(.18,.16,.09)*scale,0)
                        end
                    else
                        for _,bone in ipairs({a,b}) do
                            local size=bone.Size
                            local y=-size.Y*.32
                            local radius=max(size.X,size.Z)+.1
                            for j=0,1 do
                                local at=C(0,y+j*.16*scale,0)
                                local part0=Instance.new("Part")
                                part0.Name="AnkleRing" part0.Anchored=true part0.CanCollide=false
                                part0.CanQuery=false part0.CanTouch=false part0.CastShadow=false
                                part0.Size=V(j==0 and .095*scale or .05*scale,radius,radius)
                                part0.Shape=Enum.PartType.Cylinder
                                part0.Parent=s.model
                                local i=#s.parts+1
                                s.parts[i]=part0 s.links[i]=at*A(0,0,pi/2)
                                s.tones[i]=j+1 s.bones[i]=bone
                            end
                        end
                    end
                end
                local tint=FX.color(d)
                local glow=opt(d,2)
                if s.tint~=tint or s.glow~=glow then
                    for i,p in ipairs(s.parts) do
                        local tone=s.tones[i]
                        p.Color=tone==0 and mix(night,tint,.15) or tone==1 and tint or mix(tint,snow,.72)
                        p.Material=glow and tone>0 and Enum.Material.Neon or Enum.Material.SmoothPlastic
                    end
                    s.tint,s.glow=tint,glow
                end
                for i,p in ipairs(s.parts) do p.CFrame=s.bones[i].CFrame*s.links[i] end
                if not s.visible then s.model.Parent=env.ws s.visible=true end
            end,clearRig)
        end
        mount(FX.visor) mount(FX.pouch) mount(FX.bands)
    end
    -- Рога крепятся к самой голове. Ось изгиба задана в её локальных координатах.
    do
        local d=FX.horns
        local atan2=math.atan2 or math.atan
        local function reset(s)
            FX.hornHeight=nil
            clearRig(s)
        end
        local function shape(s,h)
            local preset=opt(d,5)
            local count=env.lite and 11 or 18
            if preset then count=count+(env.lite and 4 or 8) end
            if s.subject~=h or s.count~=count then
                startRig(s,"Horns",h)
                s.count=count
                s.shades={}
                for i=1,2*(count+2) do
                    local part=Instance.new("Part")
                    part.Name="Horn"
                    part.Anchored=true part.CanCollide=false part.CanQuery=false part.CanTouch=false part.CastShadow=false
                    part.Material=Enum.Material.SmoothPlastic
                    local ok=pcall(function()
                        local mesh=Instance.new("SpecialMesh")
                        mesh.MeshType=Enum.MeshType.Sphere
                        mesh.Parent=part
                    end)
                    if not ok then pcall(function() part.Shape=Enum.PartType.Ball end) end
                    part.Parent=s.model
                    s.parts[i]=part
                end
            end
            local skull=FX.creatorHead or h.Size
            local unit=clamp(skull.Y,.78,1.45)
            local size=unit*opt(d,1)*.01
            local spread,bend=opt(d,2)*.01,opt(d,3)*.01
            local width=opt(d,4)*.01*(.68*unit+.32*size)
            local rootX=clamp(skull.X*.269,.28*unit,.45*unit)
            local rootY=skull.Y*.30
            local rootZ=-skull.Z*.226
            local j,top=0,0
            local function spine(side,t)
                local x,y,z
                if preset then
                    -- Закрученный вариант разворачивается от виска наружу и возвращается к щеке.
                    local a=t*(3.25+1.57*bend)-.54
                    local r=1-.5*t*t
                    x=(.68*sin(t*pi*.82)+.32*t)*spread
                    y=(sin(a)*r+.514)*.73
                    z=(.857-cos(a)*r)*.48-.57*t*t
                else
                    x=(.64*t+.211*bend*sin(t*pi*1.35))*spread
                    y=1.48*t-.14*bend*sin(t*pi)
                    z=.38*t-.21*bend*sin(t*pi*1.12)
                end
                return V(side*(rootX+size*x),rootY+size*y,rootZ+size*z)
            end
            local function diameter(t)
                return width*((preset and .495 or .391)*(1-t)^.81+.009)
            end
            local function sculpt(a,b,diam,length,shade)
                j=j+1
                local delta=b-a
                local yaw=atan2(delta.X,delta.Z)
                local pitch=atan2(sqrt(delta.X*delta.X+delta.Z*delta.Z),delta.Y)
                local mid=(a+b)*.5
                s.links[j]=C(mid.X,mid.Y,mid.Z)*A(0,yaw,0)*A(pitch,0,0)
                s.parts[j].Size=V(diam,length,diam)
                s.shades[j]=shade
                top=max(top,a.Y+diam*.5,b.Y+diam*.5)
            end
            for _,side in ipairs({-1,1}) do
                local start=spine(side,0)
                for k=1,count do
                    local t=(k-.5)/count
                    local stop=spine(side,k/count)
                    local w=diameter(t)
                    local length=(stop-start).Magnitude
                    sculpt(start,stop,w,length*(k==count and 1.27 or 1.84)+w*.84,t)
                    start=stop
                end
                for _,t in ipairs({.275,.355}) do
                    sculpt(spine(side,t-.004),spine(side,t+.004),diameter(t)*1.108,
                        (t<.3 and .064 or .034)*width,-t)
                end
            end
            s.skull,s.width,s.ram=skull,opt(d,4),preset
            s.size,s.spread,s.bend=opt(d,1),opt(d,2),opt(d,3)
            s.lite,s.tint,s.dirty=env.lite,nil,true
            FX.hornHeight=top+.077
        end
        effect(d,function(s)
            local h=env.head
            if not h then if s.model then reset(s) end return end
            if env.first then
                if s.visible then s.model.Parent=nil s.visible=false end
                return
            end
            if s.subject~=h or s.skull~=(FX.creatorHead or h.Size) or s.size~=opt(d,1) or s.spread~=opt(d,2) or s.bend~=opt(d,3)
                or s.width~=opt(d,4) or s.ram~=opt(d,5) or s.lite~=env.lite then
                shape(s,h)
            end
            local tint,glow=FX.color(d),opt(d,6)
            if s.tint~=tint or s.glow~=glow then
                local low=mix(night,tint,.105)
                for i,p in ipairs(s.parts) do
                    local t=s.shades[i]
                    if t<0 then p.Color=mix(tint,snow,.66)
                    else p.Color=mix(mix(low,tint,min(1,t^1.45*1.46)),snow,max(0,t-.80)*2.91) end
                    p.Material=glow and (t<0 or t>.80) and Enum.Material.Neon or Enum.Material.SmoothPlastic
                end
                s.tint,s.glow=tint,glow
            end
            if env.first then return end
            local cf=h.CFrame
            if s.visible and s.last==cf and s.lastPose==s.links and not s.dirty then return end
            s.last,s.lastPose,s.dirty=cf,s.links,false
            for i,link in ipairs(s.links) do s.poses[i]=cf*link end
            if s.visible and s.bulk then
                s.bulk=pcall(function() env.ws:BulkMoveTo(s.parts,s.poses,Enum.BulkMoveMode.FireCFrameChanged) end)
            end
            if not s.visible or not s.bulk then
                for i,p in ipairs(s.parts) do p.CFrame=s.poses[i] end
            end
            if not s.visible then s.model.Parent=env.ws s.visible=true end
        end,reset)
    end
    local fit={}
    local function measureAccessories(head)
        local y,w=head.Size.Y*.5+.035,0
        local cf=head.CFrame
        local function test(part)
            if not part:IsA("BasePart") or (prop(part,"Transparency") or 0)>.94
                or (prop(part,"LocalTransparencyModifier") or 0)>.94 then return end
            local frame=part.CFrame
            local offset=cf:VectorToObjectSpace(frame.Position-cf.Position)
            if offset.Y<-.28 or offset.Y>4 or abs(offset.X)>2.4 or abs(offset.Z)>2 then return end
            local size=part.Size*.5
            local a=cf:VectorToObjectSpace(frame*V(size.X,0,0)-frame.Position)
            local b=cf:VectorToObjectSpace(frame*V(0,size.Y,0)-frame.Position)
            local c=cf:VectorToObjectSpace(frame*V(0,0,size.Z)-frame.Position)
            local top=offset.Y+abs(a.Y)+abs(b.Y)+abs(c.Y)
            if top<=head.Size.Y*.5 then return end
            y=max(y,min(4.5,top+.075))
            w=max(w,min(3,abs(offset.X)+abs(a.X)+abs(b.X)+abs(c.X)),
                min(3,abs(offset.Z)+abs(a.Z)+abs(b.Z)+abs(c.Z)))
        end
        local function scan(parent)
            if not parent then return end
            for _,item in ipairs(parent:GetChildren()) do
                if item:IsA("Hat") or item:IsA("Accessory") or item:IsA("Accoutrement") then
                    local handle=find(item,"Handle")
                    local weld=handle and find(handle,"AccessoryWeld")
                    if not weld or not prop(weld,"Part1") or weld.Part1==head then
                        for _,part in ipairs(item:GetDescendants()) do test(part) end
                    end
                elseif norm(item.Name)=="accessories" then
                    for _,part in ipairs(item:GetDescendants()) do test(part) end
                end
            end
        end
        scan(env.char) scan(env.skin)
        return y,w
    end
    local function fitHead(head)
        local base=head.Size.Y*.5+.035
        if fit.head~=head or fit.next<=env.age or fit.base~=base then
            local ok,y,w=pcall(measureAccessories,head)
            fit.head,fit.next,fit.base=head,env.age+.21,base
            fit.y,fit.w=ok and y or base,ok and w or 0
        end
        local top=fit.y
        if FX.models.value then
            local m=opt(FX.models,1)
            if FX.catalog[m] then top=max(top,FX.rigTop or 0)
            else
                local h=m==2 and 0 or .91
                top=max(top,h*clamp(head.Size.Y,.75,1.35)*opt(FX.models,2)*.01+.045)
            end
        end
        return max(top,FX.hornHeight or 0),fit.w
    end
    local function headFrame()
        local head=env.head
        if not head or env.first then return end
        local y,w=fitHead(head)
        return head.CFrame*C(0,y,0),clamp(head.Size.X/1.6,.76,1.3),y,w
    end
    local function hatSize(scale) return opt(FX.hat,1)*.0113*scale,opt(FX.hat,2)*.0057*scale end
    local function hsvPhase(t)
        local a=6.283185307*t
        return Color3.new(.725+.265*sin(a),.705+.235*sin(a+2.10),.80+.20*sin(a+4.19))
    end
    -- Кольцо с полым центром. В упрощённой среде используется штатный render3d.ring.
    local function band(s,head,r,width,alpha)
        if s.simple then return nil end
        local o
        local ok=pcall(function()
            o=Instance.new("CylinderHandleAdornment")
            o.Name="FrostRing"
            o.Adornee=head
            o.Height=width*.74
            o.Radius=r+width*.5
            o.InnerRadius=max(.002,r-width*.5)
            o.Angle=360
            o.DoubleSided=true
            o.Transparency=alpha
            o.AlwaysOnTop=false
            o.Parent=s.model
        end)
        if not ok then dispose(o) s.simple=true return end
        return o
    end
    local function drawBand(o,cf,r,w,tint,fade)
        if o then
            o.CFrame=cf*A(pi/2,0,0)
            if o.Color3~=tint then o.Color3=tint end
        elseif D and D.ring then
            D.ring((env.head.CFrame*cf).Position,r,w,tint,fade,false,3)
        end
    end
    do
        local d=FX.hat
        -- Одна боковая поверхность без тёмного диска снизу и без дополнительного обода.
        local function bake(s,owner)
            if s.model~=owner then return end
            local mesh,part
            local function build()
                local assets=game:GetService("AssetService")
                mesh=assets:CreateEditableMesh()
                if not mesh then return end
                local n=s.lite and 32 or 64
                local tip=mesh:AddVertex(V(0,.5,0))
                local rim={}
                for j=1,n do
                    local a=2*pi*j/n
                    rim[j]=mesh:AddVertex(V(cos(a),-.5,sin(a)))
                end
                for j=1,n do
                    mesh:AddTriangle(tip,rim[j%n+1],rim[j])
                    mesh:AddTriangle(tip,rim[j],rim[j%n+1])
                end
                if s.model~=owner then return end
                part=assets:CreateMeshPartAsync(Content.fromObject(mesh))
                if s.model~=owner then return end
                part.Name="FrostCone" part.Anchored=true
                part.CanCollide=false part.CanQuery=false part.CanTouch=false part.CastShadow=false
                part.Material=Enum.Material.SmoothPlastic
                part.Size=V(2*s.r,s.h,2*s.r)
                part.Color=FX.color(d)
                part.CFrame=s.subject.CFrame*s.offset*C(0,s.h*.5,0)
                part.Parent=owner
                s.mesh,s.cone=mesh,part
                dispose(s.basic) s.basic=nil
            end
            pcall(build)
            if s.model~=owner or s.cone~=part then dispose(part) dispose(mesh) end
        end
        effect(d,function(s)
            local cf,scale,high,wide=headFrame()
            if not cf then if s.model then clearRig(s) end return end
            local r,h=hatSize(scale)
            r=max(r,wide+.08)
            local tint=FX.color(d)
            local fresh=s.subject~=env.head or s.lite~=env.lite
            if fresh then
                startRig(s,"ChinaHat",env.head)
                s.lite=env.lite
                local cap
                local ok=pcall(function()
                    cap=Instance.new("ConeHandleAdornment")
                    cap.Adornee=env.head cap.AlwaysOnTop=false
                    cap.Name="FrostSilk" cap.Color3=tint
                    pcall(function() cap.Hollow=true cap.DoubleSided=true end)
                    cap.Parent=s.model
                end)
                if ok then s.basic=cap else dispose(cap) end
            end
            if fresh or r~=s.r or h~=s.h or s.y~=high then
                s.r,s.h,s.y=r,h,high
                s.offset=C(0,high,0)
                if s.basic then
                    s.basic.Radius=r s.basic.Height=h
                    s.basic.CFrame=s.offset*A(pi*.5,0,0)
                end
                if s.cone then s.cone.Size=V(2*r,h,2*r) end
            end
            if fresh then
                local owner=s.model
                owner.Parent=env.ws
                if task and task.defer and Content then pcall(task.defer,function() bake(s,owner) end) end
            end
            if s.cone then
                s.cone.CFrame=cf*C(0,h*.5,0)
                if s.cone.Color~=tint then s.cone.Color=tint end
            elseif s.basic then
                if s.basic.Color3~=tint then s.basic.Color3=tint end
            elseif D and D.ring then
                local n=env.lite and 9 or 16
                for i=1,n do
                    local t=(i-.5)/n
                    D.ring(cf*V(0,h*(1-t),0),r*t,r*1.08/n,tint,0,false,3)
                end
            end
            if opt(d,3) and D then
                for side=-1,1,2 do
                    local strand=cf*C(side*r*.89,0,-r*.45)*A(.15*cos(env.age*2+side),0,.112*sin(env.age*2.7+side))
                    if D.box then D.box(strand*C(0,-.17*scale,0),V(.017,.34,.017)*scale,tint,.04,false,5) end
                    if D.sphere then D.sphere(strand*V(0,-.36*scale,0),.053*scale,tint,.03,false,5) end
                    if not env.lite and D.box then
                        local tip=strand*C(0,-.44*scale,0)*A(.04*sin(env.age*4.1),0,side*.057)
                        D.box(tip,V(.062,.12,.062)*scale,tint,.10,false,5)
                    end
                end
            end
        end,clearRig)
    end
    do
        local d=FX.halo
        effect(d,function(s)
            local cf,scale,high,wide=headFrame()
            if not cf then if s.model then clearRig(s) end return end
            local height=opt(d,2)*.0057*scale
            if FX.hat.value then local _,rise=hatSize(scale) height=height+rise+.09 end
            local r=.00665*scale*opt(d,1)
            local width=clamp(r*.067,.036,.105)
            if s.subject~=env.head or s.radius~=r or s.lite~=env.lite then
                startRig(s,"Halo",env.head)
                s.radius,s.lite=r,env.lite
                s.core=band(s,env.head,r,width,.02)
                if not env.lite then
                    s.glow=band(s,env.head,r,width*2.55,.83)
                    s.inner=band(s,env.head,r*.865,width*.37,.3)
                end
                s.model.Parent=env.ws
            end
            local t=env.age
            local base=C(0,high+height+.057*sin(t*1.83),0)*A(.068*sin(t),0,.042*cos(t*1.12))
            local tint=FX.color(d)
            drawBand(s.core,base,r,width,tint,.02)
            if not env.lite then
                drawBand(s.glow,base,r,width*2.55,tint,.83)
                drawBand(s.inner,base,r*.865,width*.37,mix(tint,snow,.37),.3)
            end
            if opt(d,3) and D and D.sphere then
                local center=env.head.CFrame*base
                for j=0,1 do
                    local a=t*1.21+j*pi
                    local bead=center*V(cos(a)*r,.018*sin(3*a),sin(a)*r)
                    D.sphere(bead,width*.88,mix(tint,snow,.51),.03,false,4)
                    if not env.lite then D.sphere(bead,width*1.71,tint,.78,false,3) end
                end
            end
        end,clearRig)
    end
    do
        local d=FX.trail
        local function clear(s)
            if s.parts then for i=#s.parts,1,-1 do dispose(s.parts[i]) end end
            for key in pairs(s) do s[key]=nil end
        end
        local function add(s,kind)
            local obj=Instance.new(kind)
            s.parts[#s.parts+1]=obj
            obj.Name="FrostTrail"
            obj.Parent=s.bone
            return obj
        end
        local function attach(s)
            local a,b=add(s,"Attachment"),add(s,"Attachment")
            a.Position=s.off+V(0,s.width*.5,0)
            b.Position=s.off-V(0,s.width*.5,0)
            local trail=add(s,"Trail")
            trail.Attachment0=a trail.Attachment1=b
            trail.FaceCamera=true
            trail.Color=ColorSequence.new(s.a,s.b)
            trail.WidthScale=NumberSequence.new(1,.1)
            trail.Transparency=NumberSequence.new(.045,1)
            if NumberSequenceKeypoint then
                pcall(function()
                    local key=NumberSequenceKeypoint.new
                    trail.WidthScale=NumberSequence.new({key(0,.92),key(.1,1),key(.49,.81),key(.8,.42),key(1,.024)})
                    trail.Transparency=NumberSequence.new({key(0,.065),key(.14,.02),key(.51,.21),key(.83,.71),key(1,1)})
                end)
            end
            trail.Lifetime=s.life trail.MinLength=.035
            trail.LightEmission=.72
            trail.LightInfluence=0
            trail.Enabled=true
            s.stream=trail
            if s.glow then
                local aa,bb=add(s,"Attachment"),add(s,"Attachment")
                aa.Position=s.off+V(0,s.width*.92,0)
                bb.Position=s.off-V(0,s.width*.92,0)
                local halo=add(s,"Trail")
                halo.Attachment0=aa halo.Attachment1=bb halo.FaceCamera=true
                halo.WidthScale=trail.WidthScale halo.Color=trail.Color
                halo.Transparency=NumberSequence.new(.80,1)
                halo.Lifetime=s.life halo.MinLength=.035
                halo.LightEmission=1 halo.LightInfluence=0 halo.Enabled=true
                s.halo=halo
            end
        end
        local function configure(s,n)
            s.a=FX.color(d)
            s.gradient,s.glow=opt(d,5),opt(d,6)
            s.b=s.gradient and mix(s.a,ice,.92) or s.a
            s.width=opt(d,3)*.0034
            s.life=opt(d,2)*.01
            s.parts,s.path={},{}
            s.bone=n==3 and env.head or env.body
            local size=s.bone.Size
            if n==3 then
                local _,scale=headFrame()
                s.off=V(0,size.Y*.5+.035,(hatSize(scale or 1)))
            else
                s.off=V(0,size.Y*(n==1 and .05 or n==2 and -.45 or -1.52),size.Z*.52)
            end
            if not pcall(attach,s) then
                for _,obj in ipairs(s.parts) do dispose(obj) end
                s.parts={} s.stream=nil s.halo=nil
            end
        end
        effect(d,function(s)
            local n=opt(d,1)
            if not env.body or (n==3 and (not env.head or env.first)) then
                if s.parts then clear(s) end return
            end
            if s.body~=env.body or s.n~=n or s.head~=env.head or s.width~=opt(d,3)*.0034
                or s.glow~=opt(d,6) or s.life~=opt(d,2)*.01 or (n==3 and s.size~=opt(FX.hat,1)) then
                clear(s)
                s.body,s.head,s.n,s.size=env.body,env.head,n,opt(FX.hat,1)
                configure(s,n)
            end
            local tint=FX.color(d)
            if s.gradient~=opt(d,5) or (s.a~=tint and env.age>=(s.nextColor or 0)) then
                s.gradient=opt(d,5)
                s.a,s.b=tint,s.gradient and mix(tint,ice,.92) or tint
                s.nextColor=env.age+.085
                if s.stream then s.stream.Color=ColorSequence.new(s.a,s.b) end
                if s.halo then s.halo.Color=s.stream.Color end
            end
            local p=s.bone.CFrame*s.off
            local last=s.last
            if last and (p-last).Magnitude>8 then
                if s.stream then pcall(function() s.stream:Clear() end) end
                if s.halo then pcall(function() s.halo:Clear() end) end
                s.path={} last=nil
            end
            if not s.stream and D then
                local list=s.path
                if not list[1] or (p-list[1][1]).Magnitude>.07 then
                    table.insert(list,1,{p,env.age})
                    if #list>(env.lite and 14 or 28) then table.remove(list) end
                end
                local prev
                for i,point in ipairs(list) do
                    local t=(env.age-point[2])/s.life
                    if t>=1 then break end
                    local w=s.width*(1-t*.75)
                    local color=mix(s.a,s.b,t)
                    if prev and D.line then
                        if s.glow then D.line(prev,point[1],color,w*1.85,.80+.2*t,false,2) end
                        D.line(prev,point[1],color,w,t,false,3)
                    end
                    D.sphere(point[1],w*.51,color,t,false,3)
                    prev=point[1]
                end
            end
            if s.stream and D and opt(d,4) and last and (p-last).Magnitude>.008 then D.sphere(p,s.width*.52,s.a,.05,false,3) end
            s.last=p
        end,clear)
    end
    -- Litvin. Вложение litvin4ik.txt содержит R6 без Head, четыре ссылки на ресурсы и HatAttachment.
    -- Оставляем суставы и анимацию текущего персонажа. Все замены выполняются локально.
    do
        local d=FX.models
        local function state(id,name,failed)
            FX.creatorId,FX.creatorState,FX.creatorError=id,name,failed==true
        end
        local function reset(s)
            dispose(s.actor)
            FX.activeModel,FX.rigTop,FX.creatorHead=nil,nil,nil
            state(nil,nil)
            dispose(s.hat)
            if s.writes then restore(s.writes) end
            for _,obj in ipairs(s.made or {}) do dispose(obj) end
            for k in pairs(s) do s[k]=nil end
        end
        local function dress(s,parent,kind,field,id)
            local cloth=parent:FindFirstChildOfClass(kind)
            if not cloth then
                cloth=Instance.new(kind)
                s.made[#s.made+1]=cloth
                cloth.Name=(s.mode==1 and "FrostLitvin" or "FrostSkin")..kind
                cloth[field]=id
                cloth.Parent=parent
            else
                change(s.writes,cloth,field,id)
            end
            s.clothes[#s.clothes+1]=cloth
        end
        local function outfit(s)
            local parent=env.skin and env.skin:FindFirstChildOfClass("Humanoid") and env.skin or env.char
            pcall(dress,s,parent,"Shirt","ShirtTemplate","rbxassetid://124787968218894")
            pcall(dress,s,parent,"Pants","PantsTemplate","rbxassetid://83792319348747")
            local tan,navy=rgb(255,204,153),rgb(27,42,53)
            for _,name in ipairs({"Torso","UpperTorso","LowerTorso","Left Arm","Right Arm","Left Leg","Right Leg",
                "LeftUpperArm","LeftLowerArm","LeftHand","RightUpperArm","RightLowerArm","RightHand",
                "LeftUpperLeg","LeftLowerLeg","LeftFoot","RightUpperLeg","RightLowerLeg","RightFoot"}) do
                local part=limb({name})
                if part then change(s.writes,part,"Color",name:find("Torso") and navy or tan) end
            end
        end
        -- Данные о форме, цветах и точках крепления извлечены из трёх файлов RBXM.
        -- Внутренние меши и текстуры загружает Roblox. Модель из каталога не запрашиваем.
        local bodyNames={"Head","Torso","UpperTorso","LowerTorso","Chest","Left Arm","Right Arm","Left Leg","Right Leg",
            "LeftUpperArm","LeftLowerArm","LeftHand","RightUpperArm","RightLowerArm","RightHand",
            "LeftUpperLeg","LeftLowerLeg","LeftFoot","RightUpperLeg","RightLowerLeg","RightFoot"}
        local function applyClothes(s,look)
            local target=env.skin and env.skin:FindFirstChildOfClass("Humanoid") and env.skin or env.char
            dress(s,target,"Shirt","ShirtTemplate",look.shirt)
            dress(s,target,"Pants","PantsTemplate",look.pants)
            local graphic=target:FindFirstChildOfClass("ShirtGraphic")
            if graphic then change(s.writes,graphic,"Graphic","") end
            for _,name in ipairs(bodyNames) do
                local p=limb({name})
                if p then
                    local torso=name:find("Torso") or name=="Chest"
                    local lower=name:find("Leg") or name:find("Foot")
                    change(s.writes,p,"Color",hex(torso and look.torso or lower and look.legs or look.skin))
                end
            end
            local face=find(s.head,"face") or find(s.head,"Face")
            if face and face:IsA("Decal") then
                change(s.writes,face,"Texture",look.face)
                change(s.writes,face,"Transparency",0)
            else
                local sticker=Instance.new("Decal")
                s.made[#s.made+1]=sticker
                sticker.Name="FrostFace"
                sticker.Texture=look.face
                sticker.Parent=s.head
            end
        end
        local function mount(s,look)
            s.actor=Instance.new("Model")
            s.actor.Name="FrostAvatar"
            s.nodes,s.pieces,s.frames,s.bulk={},{},{},true
            local lower=limb({"LowerTorso"})
            local classic=limb({"Torso"})
            for i,v in ipairs(look.parts) do
                local part=Instance.new("Part")
                part.Name=v[2]
                part.Anchored=true part.CanCollide=false part.CanTouch=false part.CanQuery=false part.CastShadow=false
                part.Size=V(v[14],v[15],v[16])
                part.Parent=s.actor
                local mesh=Instance.new("SpecialMesh")
                mesh.Parent=part
                mesh.MeshType=Enum.MeshType.FileMesh
                mesh.MeshId=v[3]
                mesh.TextureId=v[4]
                -- Для R6 и R15 точки отсчёта пояса различаются на 0.8 stud.
                local origin,dy=s.body,0
                if v[1]=="Head" then origin=s.head
                elseif v[1]=="LowerTorso" then
                    origin=lower or classic or s.body
                    if not lower then dy=classic and -.8 or -1.05 end
                elseif not classic then
                    if v[9]<0 and lower then origin=lower dy=.8 else dy=-.2 end
                else origin=classic end
                local orient=A(v[11],v[12],v[13])
                s.nodes[i]={origin=origin,mesh=mesh,scale=V(v[5],v[6],v[7]),rot=orient,
                    x=v[8],y=v[9]+dy,z=v[10],extent=V(v[14],v[15],v[16])}
                s.pieces[i]=part
            end
            applyClothes(s,look)
            s.look=look
        end
        local function poseLook(s)
            if env.first then
                if s.visible then s.actor.Parent=nil s.visible=false end
                return
            end
            local size=opt(d,2)*.01*clamp(s.head.Size.Y/(s.look.rig==15 and 1.2024 or 1),.85,1.18)
            local tint=FX.color(d)
            local update=s.tint~=tint or s.size~=size
            local moved=not s.visible or update
            local top=0
            for i,n in ipairs(s.nodes) do
                if size~=s.size then
                    local k=n.origin==s.head and size or 1
                    n.at=C(n.x*k,n.y*k,n.z*k)*n.rot
                    n.mesh.Scale=n.scale*k
                    s.pieces[i].Size=n.extent*k
                    if n.origin==s.head then
                        top=max(top,(n.y+.5*(abs((n.rot*V(0,1,0)).Y)*n.extent.Y+
                            abs((n.rot*V(1,0,0)).Y)*n.extent.X+abs((n.rot*V(0,0,1)).Y)*n.extent.Z))*k)
                    end
                end
                if tint~=s.tint then n.mesh.VertexColor=V(tint.R,tint.G,tint.B) end
                local frame=n.origin.CFrame
                if frame~=n.last or update then s.frames[i]=frame*n.at n.last=frame moved=true end
            end
            if size~=s.size then
                s.top=top+.08
                s.skull=s.head.Size*size
            end
            if tint~=s.tint then
                for _,obj in ipairs(s.clothes) do
                    local old=prop(obj,"Color3")
                    if old then
                        s.tints=s.tints or {}
                        if not s.tints[obj] then
                            local write={obj,"Color3",old,tint}
                            s.tints[obj]=write s.writes[#s.writes+1]=write
                        end
                        pcall(function() obj.Color3=tint s.tints[obj][4]=obj.Color3 end)
                    end
                end
            end
            s.tint,s.size=tint,size
            if env.first then return end
            if moved then
                if s.visible and s.bulk then
                    s.bulk=pcall(function() env.ws:BulkMoveTo(s.pieces,s.frames,Enum.BulkMoveMode.FireCFrameChanged) end)
                end
                if not s.visible or not s.bulk then
                    for i,p in ipairs(s.pieces) do p.CFrame=s.frames[i] end
                end
            end
            if not s.visible then s.actor.Parent=env.ws s.visible=true end
            FX.activeModel,FX.rigTop,FX.creatorHead=FX.catalog[s.mode],s.top,s.skull
        end
        local function failLook(s,why)
            local id=FX.catalog[s.mode]
            local h,b,c,skin,mode=s.head,s.body,s.char,s.skin,s.mode
            reset(s)
            s.head,s.body,s.char,s.skin,s.mode=h,b,c,skin,mode
            s.retry=FX.retry
            state(id,"Unavailable",true)
            print("[Frost] "..tostring(id).." "..tostring(why))
        end
        local function buildHat(s)
            local obj=Instance.new("Part")
            s.hat=obj
            obj.Anchored=true obj.Name="FrostLitvinHat"
            obj.CanCollide=false obj.CanQuery=false obj.CanTouch=false obj.CastShadow=false
            obj.Size=V(.126557,.126557,.126557)
            obj.Color=rgb(163,162,165)
            obj.Material=Enum.Material.SmoothPlastic
            local mesh=Instance.new("SpecialMesh")
            s.detail=mesh
            mesh.MeshType=Enum.MeshType.FileMesh
            mesh.MeshId="rbxassetid://128387515959137"
            mesh.TextureId="rbxassetid://100400303712135"
            mesh.Parent=obj
        end
        local function resize(s,head,scale)
            local attachment=find(head,"HatAttachment")
            local anchor=prop(attachment,"CFrame") or C(0,head.Size.Y*.5,0)
            -- Обратное преобразование исходной точки крепления с наклоном 1.98 градуса.
            s.offset=anchor*A(.034485,0,0)*A(0,pi,0)*C(-.001776*scale,-.403499*scale,.220592*scale)
            s.detail.Scale=V(.09,.09,.09)*scale
            s.scale=scale
        end
        effect(d,function(s)
            if not env.char then if s.char then reset(s) end return end
            local mode=clamp(opt(d,1),1,#d.options[1].labels)
            if env.char~=s.char or s.head~=env.head or s.skin~=env.skin or mode~=s.mode or s.body~=env.body or (FX.catalog[mode] and s.retry~=FX.retry) then
                reset(s)
                s.char,s.mode,s.head,s.skin,s.body=env.char,mode,env.head,env.skin,env.body
                s.writes,s.made,s.clothes={},{},{}
                if FX.catalog[mode] then
                    s.retry=FX.retry
                    if env.head and env.body then
                        -- 1 — Litvin, 2 — White Kemono, 3 — Catboy, 4 — Dragon Kemono.
                        local look=mode==2 and FX.looks.white or mode==4 and FX.looks.dragon or
                            (limb({"UpperTorso"}) and FX.looks.guest15 or FX.looks.guest6)
                        local ok,msg=pcall(mount,s,look)
                        if not ok then failLook(s,msg) return end
                        state(FX.catalog[mode],"Ready")
                    end
                elseif mode==1 then outfit(s) end
                if mode==1 and env.head then
                    if not pcall(buildHat,s) then
                        dispose(s.hat) s.hat=nil s.detail=nil
                        print("[Frost] LitvinHat mesh unavailable")
                    end
                end
            end
            if FX.catalog[mode] then
                if s.look then
                    local ok,msg=pcall(poseLook,s)
                    if not ok then failLook(s,msg) end
                end
                return
            end
            if s.hat then
                local head=env.head
                local scale=opt(d,2)*.01*clamp(head.Size.Y,.75,1.35)
                if scale~=s.scale then resize(s,head,scale) end
                if not env.first then s.hat.CFrame=head.CFrame*s.offset end
                if s.visible~=not env.first then
                    s.visible=not env.first
                    s.hat.Parent=s.visible and env.ws or nil
                end
            end
            local col=FX.color(d)
            if s.tint~=col then
                s.tint=col
                if s.detail then s.detail.VertexColor=V(col.R,col.G,col.B) end
                for _,obj in ipairs(s.clothes) do
                    local old=prop(obj,"Color3")
                    if old and old~=col then
                        s.tints=s.tints or {}
                        if not s.tints[obj] then
                            local record={obj,"Color3",old,col}
                            s.tints[obj]=record s.writes[#s.writes+1]=record
                        end
                        pcall(function() obj.Color3=col s.tints[obj][4]=obj.Color3 end)
                    end
                end
            end
        end,reset)
    end
    -- Прячем только локальные аксессуары, не удаляя оригиналы. Новые учитываются после смены аватара.
    do
        local function reset(s)
            if s.signal then pcall(function() s.signal:Disconnect() end) end
            if s.list then restore(s.list) end
            s.char,s.list,s.signal,s.seen,s.pending=nil,nil,nil,nil,nil
        end
        local function mask(s,obj)
            if s.seen[obj] then return end
            local field,value
            if obj:IsA("BasePart") then field="LocalTransparencyModifier" value=1
            elseif obj:IsA("Decal") or obj:IsA("Texture") then field="Transparency" value=1
            elseif obj:IsA("ParticleEmitter") or obj:IsA("Beam") or obj:IsA("Trail") or obj:IsA("Light")
                or obj:IsA("BillboardGui") or obj:IsA("Sparkles") or obj:IsA("Fire") then field="Enabled" value=false end
            if field then
                if field=="LocalTransparencyModifier" and prop(obj,field)==nil then field="Transparency" end
                local count=#s.list
                change(s.list,obj,field,value)
                if #s.list==count then s.pending[obj]={field,value} end
                s.seen[obj]=true
            end
        end
        local function scan(s)
            for _,o in ipairs(s.char:GetDescendants()) do
                if o:IsA("Accessory") or o:IsA("Hat") or o:IsA("Accoutrement") or norm(o.Name)=="accessories" then
                    for _,ch in ipairs(o:GetDescendants()) do mask(s,ch) end
                end
            end
        end
        effect(FX.models,function(s)
            local id=FX.catalog[opt(FX.models,1)]
            if not opt(FX.models,3) or (id and FX.activeModel~=id) then
                if s.char then reset(s) end
                return
            end
            if s.char~=env.char then
                reset(s)
                if not env.char then return end
                s.char,s.list,s.seen,s.next,s.pending=env.char,{},{},0,{}
                pcall(function()
                    s.signal=s.char.DescendantAdded:Connect(function(o)
                        local a=o
                        for i=1,10 do
                            if not a or a==s.char then return end
                            if a:IsA("Accessory") or a:IsA("Hat") or a:IsA("Accoutrement") or norm(a.Name)=="accessories" then
                                s.next=0 return
                            end
                            a=a.Parent
                        end
                    end)
                end)
            end
            if not s.char then return end
            if env.age>=s.next then
                s.next=env.age+(s.signal and 7 or .7)
                pcall(scan,s)
            end
            if not s.check or env.age>=s.check then
                s.check=env.age+.11
                for obj,record in pairs(s.pending) do
                    if not obj.Parent then s.pending[obj]=nil
                    elseif obj[record[1]]~=record[2] then
                        change(s.list,obj,record[1],record[2])
                        s.pending[obj]=nil
                    end
                end
                for _,item in ipairs(s.list) do
                    local obj,key,old,value=table.unpack(item)
                    if obj.Parent and obj[key]~=value then obj[key]=value end
                end
            end
        end,reset)
    end
end
FX.safe("effects init",FX.install)
-- Enter пропускает заставку. RightShift сразу открывает меню.
local splash
function FX.intro()
    local FALL,FINISH=5.45,11.35
    local sin,cos,pi=math.sin,math.cos,math.pi
    local function ramp(t,start,span) return smooth(clamp((t-start)/span,0,1)) end
    local fade=group(nil,1)
    local snow,words,headings=group(fade,1),group(fade,0),group(fade,0)
    local author,handle,halo,flash=group(fade,0),group(fade,0),group(fade,0),group(fade,0)
    local white=rgb(255,255,255)
    local bg=box(gui,"Intro",xy(0,0),ud(1,0,1,0),50)
    FX.introRoot=bg
    local curtain=box(bg,"Curtain",xy(-12,-12),ud(1,24,1,24),51,hex("081125"),0,fade)
    local frost=mix(hex("86DCFF"),themes[theme.index].colors[1],.21)
    local ice=mix(frost,white,.70)
    pcall(function()
        local kp=ColorSequenceKeypoint.new
        local g=Instance.new("UIGradient")
        g.Color=ColorSequence.new({kp(0,hex("030914")),kp(.5,hex("101C37")),
            kp(.8,hex("0B1630")),kp(1,hex("111C35"))})
        g.Rotation=90
        g.Parent=curtain
        curtain.BackgroundColor3=white
    end)
    -- Слои света не требуют постобработки или новых объектов во время анимации.
    local function light(g,n,opacity)
        local holder=box(bg,"Light",xy(0,0),xy(1,1),52)
        local tint=g==flash and ice or frost
        for k=1,n do
            local r=.04+.45*k/n
            box(holder,"Bloom",ud(.5-r,0,.5-r,0),ud(2*r,0,2*r,0),52,tint,999,g,opacity*(1-r*1.86)^2)
        end
        return holder
    end
    local under=light(halo,20,.024)
    local flame=light(flash,16,.049)
    local shine=light(snow,12,.061)
    local flake=box(bg,"Snowflake",xy(0,0),xy(88,88),55)
    local function cut(a,x,y,w,h,angle,alpha)
        local b=a*pi/180
        local u,v=x*cos(b)-y*sin(b),x*sin(b)+y*cos(b)
        return box(flake,"Facet",ud(.5+(u-w/2)/96,0,.5+(v-h/2)/96,0),
            ud(w/96,0,h/96,0),55,white,2,snow,alpha or 1,a+angle)
    end
    for i=0,5 do
        local a=i*60-90
        cut(a,25.8,0,33,3.3,0)
        cut(a,43,0,5.4,5.4,45)
        cut(a,8.48,4.9,11.6,2.7,120)
        cut(a,4.4,0,4.2,2.3,0,.88)
        for j=-1,1,2 do
            cut(a,31,j*6.6,19.5,3.4,j*42)
            cut(a,21.5,j*4.4,13.6,2.65,j*45,.93)
            cut(a,15.2,j*5,13.9,2.4,-j*44,.85)
        end
        cut(a+30,30,0,3.8,3.8,45,.8)
    end
    local name="Frost.lua"
    local title=label(bg,"IntroTitle",name,xy(0,0),ud(1,0,0,130),70,white,true,center,words)
    title.ZIndex=57
    pcall(function()
        local wash=Instance.new("UIGradient")
        wash.Color=ColorSequence.new(white,ice)
        wash.Rotation=90 wash.Parent=title
    end)
    local prompt=label(bg,"SkipPrompt","Press Enter to skip.",xy(0,0),xy(180,30),16,ice,true,right,fade)
    prompt.ZIndex=56
    local credits={}
    local stages={headings,author,headings,handle}
    for i,text in ipairs({"Creator","xRevives","DS","krnl.exe"}) do
        local t=label(bg,"Credit"..i,text,xy(0,0),xy(160,28),16,white,true,left,stages[i])
        t.ZIndex=56 credits[i]=t
        if i%2==1 then t.TextColor3=frost end
    end
    local function spark(parent,g,long)
        local s=box(parent,"Ice",xy(0,0),xy(2,2),54)
        if long then
            box(s,"Glint",ud(.445,0,0,0),ud(.11,0,1,0),55,white,4,g)
            box(s,"Glint",ud(.1,0,.445,0),ud(.8,0,.11,0),55,white,4,g)
            box(s,"Diamond",ud(.352,0,.352,0),ud(.296,0,.296,0),55,ice,1,g,1,45)
        else box(s,"Grain",xy(0,0),ud(1,0,1,0),54,white,8,g) end
        return s
    end
    local particles={}
    for i=1,58 do
        local layer=group(fade,0)
        local glint=i%7==0
        local seed=(i*.618034)%1
        particles[i]={part=spark(bg,layer,glint),g=layer,seed=seed,theta=i*2.39996,
            length=glint and (i==42 and 19 or 11) or 1.4+seed*2.15}
    end
    local shards={}
    for i=1,18 do
        local g=group(fade,0)
        local angle=i*2.39996
        local shard=box(bg,"Ray",xy(0,0),xy(1,1),54,white,2,g,1,angle*180/pi)
        shards[i]={g=g,obj=shard,a=angle,phase=(i*.387)%1}
    end
    local age,W,H,side,font,pad,line,scale,creditsPad=0,0,0
    local function place(o,x,y,w,h)
        o.Size=xy(w,h) o.Position=xy(x-w*.5,y-h*.5)
    end
    local function resize(w,h)
        W,H=w,h
        scale=clamp(min(w/1000,h/640),.46,1.56)
        side=round(96*scale)
        pad=round(29*scale)
        line=round(26*scale)
        font=round(68*scale)
        title.Size=ud(1,0,0,2*font) title.TextSize=font
        place(under,W/2,H*.49,9.3*font,9.3*font)
        place(flame,W/2,H-5,side*6.7,side*4.5)
        local fs=max(11,round(14*scale))
        local width=min(W-2*pad,fs*13)
        prompt.TextSize=fs prompt.Size=xy(width,line)
        prompt.Position=ud(1,-pad-width,1,-pad-line)
        creditsPad=pad
        if w<2*pad+max(round(220*scale),172)+width+8 then creditsPad=pad+line+4 end
        for i,t in ipairs(credits) do
            t.TextSize=max(12,round(17*scale))
            t.Size=xy(max(96,round(118*scale)),line)
        end
        for _,s in ipairs(particles) do
            local d=max(1,round(s.length*scale))
            s.part.Size=xy(d,d) s.half=d*.5
        end
    end
    local function path(t)
        local v=clamp(t/FALL,0,1)
        local sway=side*.51*sin(2.3*pi*v)*sin(pi*v)^2
        return W*.5+sway,-side*.54+(H+side*.06)*(.81*v+.19*v*v)
    end
    local function drift(t,u)
        for i,s in ipairs(particles) do
            local x,y,level
            if i<=24 and u<1.6 then
                local q=(t*(.68+.19*s.seed)+s.seed)%1
                local ax,ay=path(t-q*1.47)
                x=ax+side*(.29+.48*q)*sin(s.theta+q*1.23)
                y=ay-side*.15*cos(s.theta+t)
                level=sin(pi*q)^1.55*ramp(t,0,.68)*.83*(1-ramp(u,-.04,.74))
            elseif i<=24 then
                level=0
            else
                local k=(t*.037+s.seed)%1
                local r=font*(1.9+2.55*s.seed)
                local m=ramp(u,-.08,1.68)
                local angle=s.theta+.061*t
                x=(W*(.04+((i*.709)%1)*.92)+sin(t*.72+s.theta)*side*.21)*(1-m)+m*(W*.5+r*cos(angle))
                y=(H*k)*(1-m)+m*(H*.5+r*.56*sin(angle))
                local pulse=.55+.45*sin(t*1.68+s.theta)
                level=(.24+.52*pulse)*(.36+.64*m)*ramp(t,0,.63)*(.44+.56*sin(pi*k))
                if abs(x-W*.5)<font*2.34 and abs(y-H*.56)<font*.64 then level=level*.16 end
            end
            s.g.amount=level
            if level>.001 then s.part.Position=xy(x-s.half,y-s.half) end
        end
        if u>-.06 and u<1.94 then
            for _,s in ipairs(shards) do
                local q=clamp((u-.17*s.phase)/1.31,0,1)
                local v=1-(1-q)^3
                local r=(.38+v*(1.54+2.65*s.phase))*font
                local l=(.029+sin(pi*q)^2*.33)*font
                local x=W*.5+r*cos(s.a)
                local y=H*.49+(1-v)*(H*.47)+r*.57*sin(s.a)
                s.g.amount=sin(pi*q)^2*.56
                place(s.obj,x,y,l,max(1,scale*1.3))
            end
        end
    end
    local function finish()
        splash=nil
        FX.introRoot=nil
        gui.Enabled=true
        bg.Visible=false bg:Destroy()
    end
    splash=function(dt,skip)
        if skip then finish() return end
        local w,h=render.screen_size()
        if not w or not h or w<2 or h<2 then return end
        if W~=w or H~=h then resize(w,h) end
        age=age+min(dt,.12)
        if age>=FINISH then finish() return end
        local u=age-FALL
        local x,y=path(age)
        local z=side
        local a=360*age/FALL+10*sin(2*pi*age/FALL)
        if u>0 then
            local land=ramp(u,0,.26)
            local up=ramp(u,.14,1.12)
            y=(H-side*.48)*(1-up)+up*(H*.55-font*1.19)
            z=side*(1-land+.63*up)
            a=360+120*up+3*sin(1.7*u)*up
            snow.amount=1-land+up
        end
        place(flake,x,y,z,z)
        flake.Rotation=a
        place(shine,x,y,z*3.1,z*3.1)
        flash.amount=ramp(u,-.41,.48)*(1-ramp(u,.08,.91))
        halo.amount=ramp(u,.34,1.34)
        words.amount=ramp(u,.62,.94)
        local sz=round(font*(.84+.16*words.amount))
        if title.TextSize~=sz then title.TextSize=sz end
        title.Position=ud(0,0,.55,-font+round((1-words.amount)*font*.44))
        headings.amount=ramp(u,1.78,.65)
        author.amount=ramp(u,2.12,.77)
        handle.amount=ramp(u,2.43,.77)
        for i,t in ipairs(credits) do
            local dx=i%2==0 and max(91*scale,68) or 0
            local lift=(1-stages[i].amount)*12*scale
            t.Position=ud(0,round(pad+dx),1,round(lift-creditsPad-line*(i<3 and 2 or 1)))
        end
        drift(age,u)
        fade.amount=1-ramp(age,FINISH-.86,.86)
        paintAlpha(fade,1)
        if not gui.Enabled then gui.Enabled=true end
    end
end
function FX.closeIntro()
    splash=nil
    if FX.introRoot then
        local bg=FX.introRoot
        FX.introRoot=nil
        pcall(function() bg.Visible=false bg:Destroy() end)
    end
    gui.Enabled=true
end
FX.inIntro=true
-- Заставка при загрузке отключена: скрипт сразу переходит к меню.
FX.closeIntro()
FX.inIntro=false
pcall(function() gui.ScreenInsets=Enum.ScreenInsets.None end)
pcall(function() gui.ClipToDeviceSafeArea=false end)
function FX.attachMenu()
    if gui.Parent then return end
    pcall(function() gui.Parent=game:GetService("CoreGui") end)
    if not gui.Parent then
        local player=game:GetService("Players").LocalPlayer
        if player then gui.Parent=player:FindFirstChildOfClass("PlayerGui") or player:FindFirstChild("PlayerGui") end
    end
    if gui.Parent and FX.pointerGui then FX.pointerGui.Parent=gui.Parent end
end
FX.pending[#FX.pending+1]=function() FX.safe("menu parent",FX.attachMenu) end
-- Движение курсора не должно сбрасывать кэш всего ScreenGui.
pcall(function()
    if not gui:IsA("ScreenGui") then return end
    local isolated=Instance.new("ScreenGui")
    FX.pointerGui=isolated
    isolated.Name="FrostPointer" isolated.DisplayOrder=gui.DisplayOrder+2
    isolated.IgnoreGuiInset=true isolated.ResetOnSpawn=false
    isolated.Parent=gui.Parent
    FX.cursor.Parent=isolated
end)
local margin=10
do
    local guide=Instance.new("Frame")
    guide.Name="ResizeOutline" guide.Visible=false guide.Active=false
    guide.BorderSizePixel=0 guide.BackgroundTransparency=.93 guide.ZIndex=80
    corners(guide,18)
    local edgeLine
    pcall(function()
        edgeLine=Instance.new("UIStroke")
        edgeLine.Thickness=2 edgeLine.Parent=guide
    end)
    guide.Parent=gui
    function FX.resizeOutline(d)
        if not d then
            if guide.Visible then guide.Visible=false end
            return
        end
        if not guide.Visible then
            guide.BackgroundColor3=accent
            if edgeLine then edgeLine.Color=accent end
        end
        guide.Position=xy(d.x*unit,d.y*unit)
        guide.Size=xy(d.w*unit,d.h*unit)
        guide.Visible=true
    end
end
function FX.viewSize()
    local size=gui.AbsoluteSize
    if not size or size.X<2 or size.Y<2 then
        size=game:GetService("Workspace").CurrentCamera.ViewportSize
    end
    return size.X,size.Y
end
-- render.screen_size — нативный вызов. Размер экрана меняется редко, поэтому кэш на 0.1 с.
local screenW,screenH,screenAt=0,0,nil
function FX.screenSize()
    local now=(globals and globals.realtime and globals.realtime()) or os.clock()
    if screenAt and now-screenAt<.1 then return screenW,screenH end
    local ok,w,h=pcall(render.screen_size)
    if ok and type(w)=="number" and type(h)=="number" and w>=2 and h>=2 then
        screenW,screenH,screenAt=w,h,now
    elseif not screenAt then
        return nil,nil
    end
    return screenW,screenH
end
local function viewport()
    local w,h=FX.screenSize()
    if type(w)~="number" or type(h)~="number" or w<2 or h<2 then
        local ok,vw,vh=pcall(FX.viewSize)
        w,h=ok and vw or nil,ok and vh or nil
        if not w or not h or w<2 or h<2 then return sw>0 end
    end
    if sw==w and sh==h and limitX and limitX>0 then return true end
    local first=sw==0
    local changed=sw~=w or sh~=h
    sw,sh=w,h
    local target=1
    if scaler then
        target=min(1,w/(MIN_W+margin*2),h/(MIN_H+FOOT+margin*2))
        if unit~=target then scaler.Scale=target unit=target end
    end
    limitX=round(w/unit)-margin
    limitY=round(h/unit)-margin-FOOT
    if changed then
        win.w=min(win.w,limitX-margin)
        win.h=min(win.h,limitY-margin)
        grab=nil
    end
    if first then
        win.x=floor((limitX+margin-win.w)/2)
        win.y=floor((limitY+margin-win.h)/2)
    end
    if changed and not FX.moved then
        win.x=clamp(win.x,margin,max(margin,limitX-win.w))
        win.y=clamp(win.y,margin,max(margin,limitY-win.h))
    end
    if changed then for _,p in ipairs(FX.windows) do FX.layout(p) end end
    return true
end
local function adjust(mx,my,x)
    local g=grab
    if g.profiles then FX.profileScroll(my) return end
    if g.color then g.picker.drag(g.color,x,my-win.y-round((1-alpha)*10)) return end
    if g.popup then
        g.popup.freeX=round(mx+g.dx)
        g.popup.freeY=round(my-round((1-alpha)*10)+g.dy)
        FX.layout(g.popup)
        return
    end
    if g.bar then
        scroll(g.bar,my-win.y-round((1-alpha)*10)-58-g.dy)
        return
    end
    if g.control then
        slideValue(g.control,(x-g.x)/g.len)
        return
    end
    local dx,dy=round(mx-g.mx),round(my-g.my)
    if g.dx==0 and g.dy==0 then
        FX.moved=true win.x=g.x+dx win.y=g.y+dy
        return
    end
    local draft=g.draft
    local minW,minH=min(MIN_W,limitX-margin),min(MIN_H,limitY-margin)
    if g.dx>0 then
        draft.w=clamp(g.w+dx,minW,limitX-g.x)
    elseif g.dx<0 then
        draft.x=clamp(g.x+dx,margin,g.x+g.w-minW)
        draft.w=g.w+g.x-draft.x
    end
    if g.dy>0 then
        draft.h=clamp(g.h+dy,minH,limitY-g.y)
    elseif g.dy<0 then
        draft.y=clamp(g.y+dy,margin,g.y+g.h-minH)
        draft.h=g.h+g.y-draft.y
    end
    FX.resizeOutline(draft)
end
-- Кнопка солнце/луна перетаскивается по окну. FX.daySpot хранит её место, nil — угол по умолчанию.
local dayDrag
function FX.placeDay()
    local spot=FX.daySpot
    if not (FX.dayButton and FX.sun and FX.moon) then return end
    local key=spot and (spot.x.."|"..spot.y) or "default"
    if FX.dayKey==key then return end
    FX.dayKey=key
    if spot then
        local x,y,pad=round(spot.x*zoom),round(spot.y*zoom),px(5)
        FX.dayButton.Position=xy(x,y)
        FX.sun.host.Position=xy(x+pad,y+pad)
        FX.moon.host.Position=xy(x+pad,y+pad)
    else
        FX.dayButton.Position=ud(1,-px(46),0,px(10))
        FX.sun.host.Position=ud(1,-px(41),0,px(15))
        FX.moon.host.Position=ud(1,-px(41),0,px(15))
    end
end
-- Клиент может не иметь части функций ввода: пробуем все известные варианты.
local function mouseDown(btn)
    btn=btn or 1
    local ok,v=pcall(input.is_mouse_down,btn)
    if ok and v==true then return true end
    ok,v=pcall(input.is_pointer_down,btn)
    if ok and v==true then return true end
    ok,v=pcall(input.is_held,btn)
    return ok and v==true
end
local function pointer(offset)
    local mx,my=input.get_mouse_position()
    if FX.profiles then FX.profiles.hot=nil FX.profiles.loadHot=false end
    hover,hotCard,theme.hover=nil,nil,nil
    if type(mx)~="number" or type(my)~="number" then return end
    FX.safe("cursor",FX.placeCursor,mx,my)
    local lmb,rmb=mouseDown(1),mouseDown(2)
    local held=lmb or input.is_just_pressed(1)
    local alt=rmb or input.is_just_pressed(2)
    local click,context=held and not down1,alt and not down2
    down1,down2=held,alt
    -- HUD uses unscaled screen pixels. Menu coordinates are scaled only after hit testing.
    if FX.hudPointer then
        local ok,consumed=FX.safe("HUD input",FX.hudPointer,mx,my,click,lmb)
        if ok and consumed then return end
        if not ok and grab and grab.hud then grab=nil end
    end
    mx,my=mx/unit,my/unit
    local x,y=mx-win.x,my-win.y-offset
    if grab or click or context then FX.wake=.44 end
    if grab then
        if lmb then adjust(mx,my,x)
        else
            if grab.draft then
                adjust(mx,my,x)
                local d=grab.draft
                win.x,win.y,win.w,win.h=d.x,d.y,d.w,d.h
                FX.resizeOutline(nil)
                -- Сразу пересобрать раскладку: иначе тексты и масштаб остаются от прежнего размера.
                FX.sizeDirty=true FX.alignPortrait=true
                for _,tb in ipairs(tabs) do
                    for _,fc in ipairs(tb.cards) do fc.resized=true fc.width=nil end
                end
            end
            grab=nil
        end
        return
    end
    if FX.hitPanel(x,y,click,context) then return end
    -- Кнопка солнце/луна: клик переключает тему, перетаскивание двигает её по окну.
    local daySize=px(30)
    local dayX,dayY=win.w-px(46),px(10)
    if FX.daySpot then dayX,dayY=round(FX.daySpot.x*zoom),round(FX.daySpot.y*zoom) end
    if dayDrag then
        if lmb then
            local nx=clamp(round(x-dayDrag.dx),4,max(4,win.w-daySize-4))
            local ny=clamp(round(y-dayDrag.dy),4,max(4,win.h-daySize-4))
            if nx~=dayX or ny~=dayY then
                FX.daySpot={x=nx/zoom,y=ny/zoom}
                FX.placeDay()
            end
            if abs(x-dayDrag.sx)>2 or abs(y-dayDrag.sy)>2 then dayDrag.moved=true end
            FX.wake=.44
        else
            local moved=dayDrag.moved
            dayDrag=nil
            if not moved then
                local now=globals.realtime()
                if not FX.dayAt or now-FX.dayAt>=.22 then FX.dayAt=now FX.toggleDay() end
            end
        end
        return
    end
    if x>=dayX-px(7) and x<dayX+daySize+px(7) and y>=dayY-px(5) and y<dayY+daySize+px(5) and not grab then
        if click or input.is_just_pressed(1) then
            dayDrag={dx=x-dayX,dy=y-dayY,sx=x,sy=y,moved=false}
            FX.wake=.44
        end
        return
    end
    if x>=win.w-144 and x<win.w-54 and y>=10 and y<40 then
        if click or context then FX.show(theme) end
        return
    end
    if abs(x-win.w*.5)<27 and y>=win.h-22 and y<=win.h then
        if click then theme.hiddenDock=not theme.hiddenDock theme.unsaved=true end
        return
    end
    -- Keep Settings reachable when the navigation dock is collapsed.
    if x>=4 and x<31 and y>=win.h-31 and y<win.h-3 then
        hover=5
        if click then
            if current==5 then selectTab(FX.lastPage or 1)
            else FX.lastPage=current selectTab(5) end
        end
        return
    end
    local col=(x-(win.w-DOCK_W)/2-PAD)/STEP
    if not theme.hiddenDock and col>=0 and col<FX.dockCount and y>=win.h+GAP+2 and y<win.h+FOOT-2 then
        hover=floor(col)+1
        if click then selectTab(hover) end
        return
    end
    -- Верхняя кромка тянется так же, как нижняя: полоска по центру шапки.
    if y>=0 and y<14 and abs(x-win.w*.5)<=26 then
        if click then
            grab={mx=mx,my=my,x=win.x,y=win.y,w=win.w,h=win.h,dx=0,dy=-1,
                draft={x=win.x,y=win.y,w=win.w,h=win.h}}
        end
        return
    end
    if x<0 or y<0 or x>=win.w or y>=win.h then return end
    local dx=x<8 and -1 or (x>=win.w-8 and 1 or 0)
    local dy=y<8 and -1 or (y>=win.h-8 and 1 or 0)
    if x>=win.w-35 and y>=win.h-35 then dx,dy=1,1 end
    if click and (dx~=0 or dy~=0 or y<46) then
        grab={mx=mx,my=my,x=win.x,y=win.y,w=win.w,h=win.h,dx=dx,dy=dy}
        if dx~=0 or dy~=0 then grab.draft={x=win.x,y=win.y,w=win.w,h=win.h} end
    else
        interact(tabs[current],x,y,click,context)
    end
end
local function cursor(free)
    if free and previousUnlock==nil then
        local ok,freeBefore=pcall(input.is_cursor_unlocked)
        previousUnlock=ok and freeBefore==true
        if CUSTOM_CURSOR and uis then
            if not pcall(function() previousIcon=uis.MouseIconEnabled end) then previousIcon=true end
            pcall(function() uis.MouseIconEnabled=false end)
        end
        if not pcall(input.set_cursor_unlocked,true) then pcall(input.unlock_cursor) end
        if CUSTOM_CURSOR then FX.safe("cursor start",FX.beginCursor) end
    elseif not free and previousUnlock~=nil then
        FX.cursor.Visible=false
        if CUSTOM_CURSOR then FX.safe("cursor stop",FX.endCursor) end
        if not pcall(input.set_cursor_unlocked,previousUnlock) then
            pcall(previousUnlock and input.unlock_cursor or input.lock_cursor)
        end
        if previousIcon~=nil and uis then pcall(function() uis.MouseIconEnabled=previousIcon~=false end) end
        previousUnlock,previousIcon=nil,nil
    end
end
-- Основной Enter и Enter на цифровом блоке. Не реагируем на отправку чата.
do
    local function skipIntro()
        if dead or not splash or input.is_typing() then return end
        FX.closeIntro()
    end
    for _,key in ipairs({"Return","KeypadEnter","Enter"}) do
        pcall(function() input.on_key_press(key,skipIntro) end)
    end
end
pcall(function()
    input.on_key_press("Home",function()
        if dead or not opened or input.is_typing() then return end
        FX.moved=false grab=nil dayDrag=nil
        FX.daySpot=nil
        if FX.placeDay then FX.placeDay() end
        FX.restorePlacement(nil) theme.unsaved=true
        win.x=round((sw/unit-win.w)/2) win.y=round((sh/unit-win.h-FOOT)/2)
        for _,t in ipairs(tabs) do for _,f in ipairs(t.cards) do
            f.panel.freeX=nil
            if f.panel.choices then f.panel.choices.deck.panel.freeX=nil end
        end end
        theme.panel.freeX=nil
        FX.dockPanels()
    end)
end)
-- Frost R50: independent retained HUD. No immediate-mode draws or animated positions.
function FX.initHUD()
    local h=FX.hud
    local barW,barH,keyW,keyH,rowH=164,36,196,34,27
    local activePalette
    -- Named slots keep identical RGB values from linking unrelated nodes.
    local bg,rule,fg,sub,chip,debuda,locked="bg","rule","fg","sub","chip","accent","fixed"
    local colors={}
    local layer,floating,top,keys,under
    local age,scanAt=0,0
    local refs,rows={},{}
    local function read(fn,...)
        if type(fn)=="function" then
            local ok,v=pcall(fn,...)
            if ok then return v end
        end
        return nil
    end
    local white=rgb(255,255,255)
    local function colorNode(o,prop,slot)
        if slot==locked then o[prop]=white return end
        colors[#colors+1]={o,prop,slot}
        o[prop]=activePalette[slot]
    end
    local lastPaint,lastCustom,lastMode,lastTint
    function FX.syncHUD(paint)
        local light=theme.light
        local tint=FX.opt(h,7)==true
        if activePalette and lastPaint==paint and lastCustom==h.paint and lastMode==light and lastTint==tint then return end
        local main=paint and paint.light or hex(light and "39588C" or "82CFFF")
        if h.paint and h.paint>1 then main=FX.color(h,main) end
        local base=paint and paint.dock or hex(light and "FAFBFF" or "101722")
        if tint then base=mix(base,main,light and .12 or .18) end
        local p={bg=base,rule=mix(base,main,.44),chip=mix(base,main,.13),accent=main,
            fg=light and hex("10192B") or hex("FAFCFF"),sub=light and hex("33425B") or hex("CDDCF1"),
            bevel=mix(base,main,.28),shine=mix(base,main,.77),keyInk=light and mix(main,ink,.40) or mix(main,white,.32)}
        for _,v in ipairs(colors) do
            local k=v[3]
            if not activePalette or activePalette[k]~=p[k] then v[1][v[2]]=p[k] end
        end
        activePalette=p
        lastPaint,lastCustom,lastMode,lastTint=paint,h.paint,light,tint
    end
    local function pos(x,y) return UDim2.new(0,x,0,y) end
    local function putAt(panel,x,y)
        if panel.x~=x or panel.y~=y then
            panel.x,panel.y=x,y
            panel.root.Position=pos(x,y)
        end
    end
    local function locate(panel,key,w,b,gap,baseY)
        -- Anchor to the header so newly active keys never shift the list upwards unless it would clip.
        local maxX=max(0,w-panel.width)
        local rangeY=max(0,b-(panel==top and panel.height or keyH))
        local maxY=max(0,b-panel.height)
        panel.maxX,panel.maxY,panel.rangeY=maxX,maxY,rangeY
        panel.slot=key
        local packed=theme[key]
        local x,y=maxX-gap,baseY
        if packed>0 then
            packed=packed-1
            x=round(floor(packed/4096)*maxX/4095)
            y=round((packed%4096)*rangeY/4095)
        end
        putAt(panel,clamp(x,0,maxX),clamp(y,0,maxY))
    end
    local function contains(p,x,y)
        return p and p.root.Visible and p.x and x>=p.x and x<p.x+p.width and y>=p.y and y<p.y+p.height
    end
-- Temporary alignment guides for HUD editing. The same two frames are reused across drags.
    local guideX,guideY
    local function hideGuides()
        if guideX and guideX.node.Visible then guideX.node.Visible=false end
        if guideY and guideY.node.Visible then guideY.node.Visible=false end
    end
    local function alignAxis(start,length,limit,other,otherLength,edge)
        local best,mark,delta=start,nil,4
        local function try(target,line)
            local dist=abs(start-target)
            if target>=0 and target<=limit and dist<delta then
                best,mark,delta=target,line,dist
            end
        end
        if other then
            try(other,other)
            try(other+otherLength-length,other+otherLength)
        end
        local screen=limit+length
        try(round(limit*.5),round(screen*.5))
        try(edge,edge)
        try(limit-edge,screen-edge)
        return best,mark
    end
    local function guided(p,x,y)
        local other=p==keys and top or keys
        if not other.root.Visible then other=nil end
        local edge=FX.opt(h,5)
        local xx,gx=alignAxis(x,p.width,p.maxX,other and other.x,other and other.width,edge)
        local yy,gy=alignAxis(y,p.height,p.maxY,other and other.y,other and other.height,edge)
        if gx and guideX.at~=gx then guideX.at=gx guideX.node.Position=pos(gx,0) end
        if gy and guideY.at~=gy then guideY.at=gy guideY.node.Position=pos(0,gy) end
        guideX.node.Visible=gx~=nil guideY.node.Visible=gy~=nil
        return xx,yy
    end
    function FX.hudPointer(mx,my,click,held)
        if grab and not grab.hud then return false end
        if not opened or not floating or not floating.Enabled then
            if grab and grab.hud then grab=nil end
            return false
        end
        if grab then
            local p=grab.hud
            if not p.root.Visible then hideGuides() grab=nil return true end
            local x=clamp(round(mx-grab.ox),0,p.maxX)
            local y=clamp(round(my-grab.oy),0,p.maxY)
            if grab.moved or x~=p.x or y~=p.y then
                grab.moved=true
                x,y=guided(p,x,y)
            end
            if x~=p.x or y~=p.y then
                local a=round(x*4095/max(1,p.maxX))
                local b=round(y*4095/max(1,p.rangeY))
                theme[p.slot]=1+a*4096+b
                theme.unsaved=true
                putAt(p,x,y)
            end
            if not held then hideGuides() grab=nil end
            return true
        end
        local p
        if contains(keys,mx,my) then p=keys
        elseif contains(top,mx,my) then p=top end
        if not p then return false end
        if click and held then
            grab={hud=p,ox=mx-p.x,oy=my-p.y}
        end
        return true
    end
    local function frame(p,name,x,y,w,b,c,r)
        local f=Instance.new("Frame")
        f.Name=name f.Active=false f.BorderSizePixel=0
        f.Position=pos(x,y) f.Size=pos(w,b)
        f.BackgroundTransparency=c and 0 or 1
        if c then colorNode(f,"BackgroundColor3",c) end
        if r then corners(f,r) end
        f.Parent=p
        return f
    end
    local fonts={}
    pcall(function()
        local family="rbxasset://fonts/families/BuilderSans.json"
        fonts.unit=Font.new(family,Enum.FontWeight.Medium,Enum.FontStyle.Normal)
        fonts.label=Font.new(family,Enum.FontWeight.SemiBold,Enum.FontStyle.Normal)
        fonts.number=Font.new(family,Enum.FontWeight.Bold,Enum.FontStyle.Normal)
    end)
    local function label(p,name,s,x,y,w,b,size,c,bold,align,shadow)
        local t=Instance.new("TextLabel")
        t.Name=name t.Active=false t.BackgroundTransparency=1 t.BorderSizePixel=0
        t.Position=pos(x,y) t.Size=pos(w,b)
        t.Text=s colorNode(t,"TextColor3",c) t.TextSize=size t.TextXAlignment=align or left
        t.TextWrapped=false t.ZIndex=3
        t.Font=fallbackRegular
        pcall(function()
            t.Font=bold and Enum.Font.GothamBold or Enum.Font.GothamMedium
            local number=name=="FPS" or name=="Ping" or name=="Key"
            local face=(number and fonts.number or bold and fonts.label or fonts.unit) or (bold and strong or regular)
            if face then t.FontFace=face end
        end)
        pcall(function() t.TextTruncate=Enum.TextTruncate.AtEnd end)
        if shadow then t.TextStrokeTransparency=.35 t.TextStrokeColor3=ink end
        t.Parent=p
        return t
    end
    local function put(t,s)
        if t.Text~=s then t.Text=s end
    end
    local function show(t,b)
        if t.Visible~=b then t.Visible=b end
    end
    -- A single 22 px flake. Each branch is positioned from the same centre;
    -- there are no nested rotations or font-dependent snowflake characters.
    local function snow(p,x,y)
        local tone=debuda
        local root=frame(p,"Snowflake",x,y,22,22)
        local function bar(name,cx,cy,w,b,angle,c)
            local a=frame(root,name,cx-w*.5,cy-b*.5,w,b,c,1)
            a.Rotation=angle
        end

        for i=0,5 do
            local angle=30+60*i
            local rad=math.rad(angle)
            local u,v=math.cos(rad),math.sin(rad)
            bar("Stem",11+u*6.8,11+v*6.8,8.5,2,angle,tone)
            bar("Crystal",11+u*2.7,11+v*2.7,3.8,1.5,angle+90,tone)
            for _,side in ipairs({-1,1}) do
                bar("Branch",11+u*7.2-v*side*1.65,11+v*7.2+u*side*1.65,5.6,1.5,angle+side*44,tone)
            end
        end
    end
    local function edgeLine(f,c,weight)
        local ok,result=pcall(function()
            local stroke=Instance.new("UIStroke")
            colorNode(stroke,"Color",c)
            stroke.Thickness=1 stroke.Transparency=1-weight stroke.Parent=f
            return stroke
        end)
        if ok then return result end
    end
    local function glowLine(f,name,x,y,w,c)
        local line=frame(f,name,x,y,w,1,c)
        pcall(function()
            local g=Instance.new("UIGradient")
            local pt=NumberSequenceKeypoint.new
            g.Transparency=NumberSequence.new({pt(0,1),pt(.22,.38),pt(.46,.02),pt(.71,.44),pt(1,1)})
            g.Parent=line
        end)
        return line
    end
    local function strip(p,name,x,w,ht,r)
        local box=frame(p,name,x,0,w,ht,bg,r)
        box.BackgroundTransparency=.36
        local border=edgeLine(box,rule,.62)
        local wash=frame(box,"Wash",0,0,w,ht,debuda,r)
        wash.BackgroundTransparency=.90
        wash.Size=UDim2.new(1,0,1,0)
        pcall(function()
            local pt=NumberSequenceKeypoint.new
            local grad=Instance.new("UIGradient")
            grad.Transparency=NumberSequence.new({pt(0,.01),pt(.22,.38),pt(.7,1),pt(1,1)})
            grad.Rotation=24
            grad.Parent=wash
        end)
        local ice=glowLine(box,"TopLight",r-1,0,w-r*2+2,"shine")
        ice.BackgroundTransparency=.30
        return box,border
    end
    local function focusBorder(panel)
        local selected=opened and grab and grab.hud==panel or false
        if not panel.border or selected==panel.selected then return end
        panel.selected=selected
        panel.border.Transparency=selected and .04 or .38
        panel.border.Thickness=selected and 2 or 1
    end
    local function mark(p,x,y)
        local f=frame(p,"Snowflake",x,y,18,18)
        for i=0,5 do
            local angle=i*60+30
            local a=math.rad(angle)
            local u,v=math.cos(a),math.sin(a)
            local function ray(n,d,off,width,deg)
                local seg=frame(f,n,9+u*d-v*off-width/2,8.2+v*d+u*off,width,1.6,debuda,1)
                seg.Rotation=angle+deg
            end
            ray("Stem",5,0,7.8,0)
            for _,side in ipairs({-1,1}) do ray("Fin",5.5,side*1.25,4,side*44) end
        end
    end
    -- Debuda: one compact reading strip and a separate, draggable list.
    local function metric(p,id,x,unit)
        local amount=label(p,id,"--",x,4,36,28,16,fg,true,right)
        label(p,id.."Unit",unit,x+39,5,21,28,12,sub,false)
        return amount
    end
    local function makeTop()
        local p,border=strip(floating,"FrostBar",0,barW,barH,12)
        local light=frame(p,"HaloPin",6,4,28,28,debuda,10)
        light.BackgroundTransparency=.875
        mark(p,11,9)
        local divider=frame(p,"Divider",96,10,1,16,rule,1)
        divider.BackgroundTransparency=.24
        return {root=p,border=border,width=barW,height=barH,fps=metric(p,"FPS",31,"fps"),
            ms=metric(p,"Ping",96,"ms")}
    end
    local function updateTop(dt)
        local t=top
        local ft=read(globals.frametime)
        if type(ft)~="number" or ft<=0 or ft~=ft then ft=dt end
        -- Average frame duration, not reciprocals. The time constant is independent of frame rate.
        local tau=(FX.opt(h,6) or 320)*.001
        if not t.avg or tau<=0 or age-(t.sample or age)>1 then
            t.avg=ft
        else
            local weight=1-math.exp(-min(dt,.12)/tau)
            t.avg=t.avg+(min(.25,ft)-t.avg)*weight
        end
        t.sample=age
        local fps=round(1/t.avg)
        if tau>0 and t.lastFPS and (age<(t.nextFPS or 0) or abs(1/t.avg-t.lastFPS)<.68) then
            fps=t.lastFPS
        end
        local ms=t.lastPing
        if age>=(t.pingAt or 0) then
            local sec=read(client.latency)
            ms=type(sec)=="number" and sec>=0 and round(sec*1000) or nil
            t.pingAt=age+.045
        end
        if fps~=t.lastFPS then
            t.lastFPS=fps t.nextFPS=age+.085
            t.fps.TextSize=fps>=10000 and 11 or fps>=1000 and 14 or 16
            t.fps.Text=fps and tostring(fps) or "--"
        end
        if ms~=t.lastPing then
            t.lastPing=ms
            t.ms.TextSize=ms and (ms>=10000 and 11 or ms>=1000 and 14 or 16) or 16
            t.ms.Text=ms and tostring(ms) or "--"
        end
    end
    local function makeKeys()
        local p,border=strip(floating,"Keybinds",0,keyW,keyH,12)
        local line=glowLine(p,"HeaderRule",5,keyH-4,keyW-10,"bevel")
        line.BackgroundTransparency=.12
        local icon=frame(p,"Keyboard",12,11,19,13,debuda,3)
        frame(icon,"Inset",1,1,17,11,bg,2)
        for i=0,3 do
            frame(icon,"Notch",3+4*i,3,1.5,1.5,debuda)
            frame(icon,"Notch",3+4*i,6,1.5,1.5,debuda)
        end
        frame(icon,"Space",5,9,9,1,debuda,1)
        local title=label(p,"Title","Keybinds",39,3,keyW-48,26,13,fg,true)
        return {root=p,title=title,rule=line,border=border,items={},width=keyW,height=keyH}
    end
    local known={doubletap="Double Tap",freestanding="Freestand",freestand="Freestand",
        slowwalk="Slow Walk",quickpeek="Quick Peek",hideshots="Hide Shots",
        autopeek="Auto Peek",fakeduck="Fake Duck",inverter="Inverter",
        forcebodyaim="Body Aim",forcesafepoint="Safe Point"}
    local ignore={none=true,unknown=true,always=true,hold=true,toggle=true,off=true,
        on=true,disabled=true,enabled=true,active=true,inactive=true,never=true,unbound=true}
    local function keyName(k)
        if type(k)=="table" then
            k=k.key or k.Key or k.keyCode or k.keycode or k.KeyCode or k.bind or k.hotkey or k.keybind
            if type(k)=="table" then k=k.key or k.Key or k.KeyCode or k.Name end
        end
        if type(k)=="number" and k%1==0 then
            if k>=97 and k<=122 then k=string.char(k-32)
            elseif k>=48 and k<=57 or k>=65 and k<=90 then k=string.char(k) end
        end
        if type(k)=="userdata" then
            k=tostring(k)
            if not k:match("^Enum%.") then return nil end
        end
        if type(k)~="string" then return nil end
        k=k:gsub("^Enum%.KeyCode%.",""):gsub("^Enum%.UserInputType%.",""):gsub("^MouseButton","M")
        if #k==0 or #k>15 or ignore[k:lower()] or not k:match("^[%w_]+$") then return nil end
        return #k==1 and k:upper() or k
    end
    local function scan()
        local list=ui.list()
        local found,seen={},{}
        local function collect(path,item)
            if type(path)~="string" then return end
            local name=path:match("([^>]+)$")
            if not name or seen[path] then return end
            name=name:match("^%s*(.-)%s*$")
            local meta=type(item)=="table" and item or {}
            local kind=tostring(meta.kind or meta.type or ""):lower()
            local clean=name:lower():gsub("[^a-z]",""):gsub("hotkey$",""):gsub("keybind$","")
            local title=known[clean]
            if not (title or kind=="keybind" or kind=="hotkey" or keyName(meta)) then return end
            local ok,main,hot=pcall(ui.reference,path)
            if not ok or not (main or hot) then
                main,hot=meta.ref or meta.handle or meta,nil
            end
            if main or hot then
                seen[path]=true
                found[#found+1]={name=title or name,ref=hot or main,base=hot and main,meta=meta}
            end
        end
        for path,item in pairs(list.paths or {}) do
            if type(path)=="number" then
                collect(type(item)=="table" and (item.path or item.name) or item,item)
            else collect(path,item) end
        end
        for path,item in pairs(list.elements or {}) do
            if type(item)=="table" then collect(item.path or item.name or path,item) end
        end
        for _,path in ipairs(list) do collect(path,nil) end
        table.sort(found,function(a,b) return a.name<b.name end)
        refs=found
    end
    local function handleValue(ref)
        return ref:get()
    end
    local function readHandle(ref)
        if ui.get then
            local ok,a,b,c=pcall(ui.get,ref)
            if ok and (a~=nil or b~=nil or c~=nil) then return a,b,c end
        end
        if type(ref)=="table" or type(ref)=="userdata" then
            local ok,a,b,c=pcall(handleValue,ref)
            if ok then return a,b,c end
        end
    end
    local function binding(r)
        local a,b,c=readHandle(r.ref)
        local key=keyName(c) or keyName(b) or keyName(a)
        if not key and type(r.ref)=="table" then key=keyName(r.ref) end
        if not key and type(r.base)=="table" then key=keyName(r.base) end
        key=key or keyName(r.meta)
        local enabled
        if type(b)=="boolean" then enabled=b
        elseif type(a)=="boolean" then enabled=a
        elseif type(a)=="table" then
            enabled=a.active
            if enabled==nil then enabled=a.Active end
            if enabled==nil then enabled=a.state end
            if enabled==nil then enabled=a.enabled end
        end
        if enabled==nil and r.base then enabled=readHandle(r.base) end
        if enabled==nil and key then enabled=read(input.is_key_down,key) end
        return enabled==true,key
    end
    local shortKey={LeftShift="LShift",RightShift="RShift",LeftControl="LCtrl",RightControl="RCtrl",
        LeftAlt="LAlt",RightAlt="RAlt",MouseWheelUp="MW+",MouseWheelDown="MW-",CapsLock="Caps",
        Backspace="Back",PageUp="PgUp",PageDown="PgDn",MouseButton4="M4",MouseButton5="M5",
        Insert="Ins",Delete="Del",Escape="Esc",Return="Enter",Space="Space",LeftMeta="LWin",
        RightMeta="RWin",NumLock="Num",KeypadEnter="NumEnt",LeftBracket="[",RightBracket="]",
        KeypadZero="Num0",KeypadOne="Num1",KeypadTwo="Num2",KeypadThree="Num3",
        KeypadFour="Num4",KeypadFive="Num5",KeypadSix="Num6",KeypadSeven="Num7",
        KeypadEight="Num8",KeypadNine="Num9"}
    local function newRow(i)
        local line=frame(keys.root,"Bind",0,32+(i-1)*rowH,keyW,25)
        local pin=frame(line,"Live",14,10,5,5,debuda,1)
        pin.Rotation=45
        local name=label(line,"Action","",28,0,146,25,12,fg,true)
        local cap=frame(line,"Keycap",keyW-44,4,30,18,rule,5)
        local face=frame(cap,"KeyFace",0,0,30,16,chip,5)
        face.Size=UDim2.new(1,0,1,-2)
        edgeLine(face,"bevel",.83)
        local key=label(cap,"Key","",0,0,30,16,11,"keyInk",true,center)
        key.Size=UDim2.new(1,-4,1,-2)
        key.Position=pos(2,0)
        return {root=line,name=name,cap=cap,value=key}
    end
    local function updateKeys()
        if age>=scanAt then
            scanAt=age+1.5
            if ui and ui.list then pcall(scan) end
        end
        local count=0
        local function add(name,key)
            for i=1,count do
                if rows[i].name==name then return end
            end
            count=count+1
            local r=rows[count] or {}
            rows[count]=r r.name=name r.key=key
        end
        local double=read(rage and (rage.is_double_tap_active or rage.is_dt_active))
        for _,r in ipairs(refs) do
            local on,key=binding(r)
            if r.name=="Double Tap" and double~=nil then on=double end
            if on and key then add(r.name,key) end
        end
        show(keys.root,count>0 or opened)
        if keys.lang~=FX.lang then
            keys.lang=FX.lang
            put(keys.title,FX.lang=="ru" and "Кейбинды" or "Keybinds")
        end
        if keys.total~=count then
            keys.total=count
            show(keys.rule,count>0)
            keys.height=keyH+count*rowH
            keys.root.Size=pos(keys.width,keys.height)
            for i=count+1,#keys.items do show(keys.items[i].root,false) end
        end
        for i=1,count do
            local row=keys.items[i] or newRow(i)
            keys.items[i]=row
            show(row.root,true)
            put(row.name,rows[i].name)
            local k=rows[i].key
            if row.key~=k then
                row.key=k
                local text=shortKey[k] or k
                local width=clamp(#text*7+10,30,96)
                row.cap.Size=pos(width,18)
                row.cap.Position=pos(keyW-14-width,4)
                row.name.Size=pos(keyW-50-width,25)
                row.value.TextSize=#text>11 and 10 or 11
                put(row.value,text)
            end
        end
    end
    local function makeCenter()
        local p=frame(layer,"CenterHUD",0,0,144,78)
        snow(p,41,0)
        label(p,"Brand","Frost",67,0,39,22,14,locked,true,left,true)
        glowLine(p,"Accent",30,25,84,locked)
        local edge=glowLine(p,"Reflection",35,26,74,locked)
        edge.BackgroundTransparency=.58
        local labels={}
        for i=1,3 do
            labels[i]=label(p,"Info","",0,30+(i-1)*15,144,15,12,locked,true,center,true)
        end
        return {root=p,labels=labels}
    end
    local function updateCenter(offset,manual)
        if under.offset~=offset then
            under.offset=offset
            under.root.Position=UDim2.new(.5,-72,.5,offset)
        end
        local hc=read(rage and rage.get_hitchance)
        local dmg=read(rage and rage.get_min_damage)
        local n=0
        local function row(s)
            n=n+1
            local t=under.labels[n]
            put(t,s) show(t,true)
        end
        if type(hc)=="number" then row("HC: "..round(hc).."%") end
        if type(dmg)=="number" and dmg>0 then
            row("DMG: "..(dmg>100 and "HP+"..round(dmg-100) or tostring(round(dmg))))
        end
        if aa and aa.get_manual then row("MAN: "..(manual or "AUTO"):upper()) end
        for i=n+1,3 do show(under.labels[i],false) end
    end
    function FX.dropHUD()
        if layer then layer:Destroy() end
        if floating then floating:Destroy() end
        if grab and grab.hud then grab=nil end
        layer,floating,top,keys,under=nil,nil,nil,nil,nil
        colors={} guideX,guideY=nil,nil
    end
    local function build()
        layer=Instance.new("ScreenGui")
        layer.Name="FrostHUD" layer.IgnoreGuiInset=true layer.ResetOnSpawn=false
        layer.DisplayOrder=180 layer.Enabled=false
        pcall(function() layer.ZIndexBehavior=Enum.ZIndexBehavior.Sibling end)
        floating=Instance.new("ScreenGui")
        floating.Name="FrostPanels" floating.IgnoreGuiInset=true floating.ResetOnSpawn=false
        floating.Enabled=false floating.DisplayOrder=181
        pcall(function() floating.ZIndexBehavior=Enum.ZIndexBehavior.Sibling end)
        guideX={node=frame(floating,"AlignX",0,0,1,1,debuda)}
        guideY={node=frame(floating,"AlignY",0,0,1,1,debuda)}
        guideX.node.Size=UDim2.new(0,1,1,0)
        guideY.node.Size=UDim2.new(1,0,0,1)
        for _,g in ipairs({guideX,guideY}) do
            g.node.Visible=false g.node.BackgroundTransparency=.35
        end
        top=makeTop() keys=makeKeys() under=makeCenter()
        keys.root.ZIndex=2
        -- Reuse the menu's resolved PlayerGui when CoreGui is redirected.
        local parent=gui.Parent or game:GetService("CoreGui")
        floating.Parent=parent
        layer.Parent=parent
    end
    function FX.drawHUD(dt)
        if not opened or not grab or not grab.hud then hideGuides() end
        local bar,binds,centered=FX.opt(h,1),FX.opt(h,2),FX.opt(h,3)
        if splash or not h.value or not (bar or binds or centered) then
            if layer and layer.Enabled then layer.Enabled=false end
            if floating and floating.Enabled then floating.Enabled=false end
            if top then top.avg=nil top.nextFPS=nil end
            return
        end
        age=age+dt
        local w,b=FX.screenSize()
        if not w or not b or w<(binds and keyW or barW) or b<barH+keyH+7 then
            if layer and layer.Enabled then layer.Enabled=false end
            if floating and floating.Enabled then floating.Enabled=false end
            return
        end
        FX.syncHUD(theme.paint)
        if not layer then build() end
        if gui.Parent and (not floating.Parent or not layer.Parent) then
            floating.Parent=gui.Parent
            layer.Parent=gui.Parent
        end
        local gap=min(FX.opt(h,5),max(4,w-max(keys.width,top.width)-4))
        local refresh=keys.screenHeight~=b or age>=(keys.refreshAt or 0) or keys.opened~=opened or keys.binds~=binds or keys.centered~=centered
            or keys.offset~=FX.opt(h,4) or (grab and grab.hud)
        local manual
        keys.screenHeight=b
        if refresh and (binds or centered) then
            manual=read(aa and aa.get_manual)
            if type(manual)~="string" or manual=="" or manual=="Auto" then manual=nil end
            keys.refreshAt=age+.025
        end
        keys.opened,keys.binds,keys.centered,keys.offset=opened,binds,centered,FX.opt(h,4)
        show(top.root,bar) show(under.root,centered)
        if bar then
            updateTop(dt)
            locate(top,"hudPos",w,b,gap,gap)
        else top.avg=nil top.nextFPS=nil end
        if binds then
            if refresh then updateKeys() end
            locate(keys,"keysPos",w,b,gap,gap+(bar and top.height+7 or 0))
        else show(keys.root,false) end
        if centered and refresh then updateCenter(min(FX.opt(h,4),max(0,floor(b/2)-78)),manual) end
        focusBorder(top)
        focusBorder(keys)
        local order=opened and gui.DisplayOrder+1 or 181
        if floating.DisplayOrder~=order then floating.DisplayOrder=order end
        if not floating.Enabled then floating.Enabled=true end
        if not layer.Enabled then layer.Enabled=true end
    end
end
if not FX.safe("HUD init",FX.initHUD) then
    FX.syncHUD,FX.drawHUD,FX.hudPointer=nil,nil,nil
end
local lastX,lastY,lastW,lastH
function FX.menuFrame(dt,first)
    elapsed=elapsed+dt
    local p=duration==0 and 1 or min(1,elapsed/duration)
    alpha=opened and 1-(1-origin)*(1-p)^3 or origin*(1-smooth(p))
    if not opened and p==1 then
        alpha=0
        -- GUI не выключаем: пересборка всего дерева при каждом открытии давала микро-фризы.
        holder.Visible=false
        FX.resizeOutline(nil)
        FX.cursor.Visible=false
        FX.hideAll()
        cursor(false)
        return
    end
    if not gui.Enabled then gui.Enabled=true end
    -- После первого открытия разрешаем достраивать вкладки в фоне: тогда
    -- переключение не собирает сотни объектов на глазах.
    if opened then FX.prebuild=true end
    if not gui.Parent then FX.safe("menu parent",FX.attachMenu) end
    local ready=viewport()
    local offset=round((1-alpha)*10)
    if opened and ready and not first then FX.safe("pointer",pointer,offset) end
    if grab and grab.draft and alpha==1 then return end
    if not grab or not grab.draft then FX.resizeOutline(nil) end
    local x,y=round(win.x*unit),round((win.y+offset)*unit)
    if x~=lastX or y~=lastY then
        holder.Position=xy(x,y)
        lastX,lastY=x,y
    end
    if FX.sizeDirty then FX.sizeDirty=false lastW,lastH=nil,nil end
    if lastW~=win.w or lastH~=win.h then
        root.Size=xy(win.w,win.h)
        local pt=round(20*clamp(min((win.h-77)/themeHeight,(win.w-32)/440),1,1.30))
        if title.TextSize~=pt then title.TextSize=pt end
        lastW,lastH=win.w,win.h
    end
    FX.safe("layout",reflow)
    if opened and FX.rays then FX.safe("sky motion",FX.liveSky,dt) end
    local ok,recolor=FX.safe("menu palette",updatePalette,dt)
    if not ok then recolor=false end
    local opacity=theme.opacity.value/100
    local running=FX.wake or 0
    if FX.prevHover~=hover or FX.prevHot~=hotCard or FX.prevDock~=theme.hiddenDock or
        FX.prevW~=win.w or FX.prevH~=win.h or FX.prevState~=FX.creatorState or FX.prevPanels~=#FX.windows then
        FX.prevHover,FX.prevHot,FX.prevDock=hover,hotCard,theme.hiddenDock
        FX.prevW,FX.prevH,FX.prevState,FX.prevPanels=win.w,win.h,FX.creatorState,#FX.windows
        running=.44
    end
    -- При вводе с клавиатуры палитра должна обновиться даже без движения мыши.
    if running<=0 and #FX.windows>0 then
        for _,p in ipairs(FX.windows) do
            local k=p.picker
            if p.open and k and not k.edit and k.display and k.input.Text~=k.display and not input.is_typing() then
                running=.16 break
            end
        end
    end
    FX.wake=max(0,running-dt)
    if running>0 or grab or recolor or alpha<1 or (theme.expanded and theme.prevHover~=theme.hover)
        or (FX.profiles and FX.profiles.panel and FX.profiles.panel.open) or (tabs[current].span or 0)>0 then
        FX.safe("cards",animateCards,tabs[current],dt)
        FX.safe("dock",animateDock,dt,recolor)
    end
    if windowAlpha.opacity~=opacity then windowAlpha.amount=approach(windowAlpha.opacity,opacity,26,dt) end
    scene.amount=alpha
    if scene.dirty or scene.last~=alpha then paintAlpha(scene,1) end
    if theme.unsaved and not grab then saveTheme() end
end

-- RightShift commits a visible frame before unlocking the cursor.
function FX.toggleMenu()
    if dead then return end
    local ok,typing=pcall(input.is_typing)
    if ok and typing then return end
    if splash then FX.closeIntro() end
    opened=not opened
    FX.wake=.47
    grab,hover,hotCard,dayDrag=nil,nil,nil,nil
    theme.hover=nil
    if opened then
        holder.Visible=true
        gui.Enabled=true
        alpha,origin,elapsed,duration=1,1,0,0
        down1,down2=mouseDown(1),mouseDown(2)
        local drawn=FX.safe("open",FX.menuFrame,1/60,true)
        if not drawn and scene.last~=1 then
            scene.amount=1
            FX.safe("visibility",paintAlpha,scene,1)
        end
        cursor(true)
    else
        origin,elapsed,duration=alpha,0,.12*alpha
        cursor(false)
        FX.safe("clear fields",FX.clearFields)
        if theme.unsaved then FX.safe("save",saveTheme) end
    end
end
do
    -- Share one rising edge between the callback and the held-key fallback.
    local held=false
    local function onPress()
        if dead or held then return end
        held=true
        FX.toggleMenu()
    end
    function FX.pollMenu()
        local ok,down=pcall(input.is_key_down,KEY)
        if ok and down==true then
            onPress()
        else
            held=false
        end
    end
    FX.safe("RightShift",input.on_key_press,KEY,onPress)
end

function FX.loadMenuArt()
    -- Портрет грузим в первую очередь: иначе он ждёт все иконки и «появляется через время».
    if loadPortrait then
        if not FX.safe("portrait",loadPortrait) then loadPortrait=nil end
    elseif nextMask<=#icons then
        local ok,done=FX.safe("icon",drawMask,nextMask)
        if not ok or done then nextMask=nextMask+1 end
    end
    if FX.loadSky and not FX.safe("sky",FX.loadSky) then FX.loadSky=nil end
    if #FX.pending>0 then FX.safe("card",FX.buildNext,opened and tabs[current] or false,not opened and FX.prebuild) end
end

-- Авто-стоп (перенос из HvH AIO v7.9). Работает только когда включён.
do
    local min,max,abs=math.min,math.max,math.abs
    local cool,busting,stopNow=0,false,false
    local lastJump,lastStep,pulse=0,0,0

    local function clock()
        local ok,v=pcall(globals.realtime)
        if ok and type(v)=="number" then return v end
        return os.clock()
    end
    local function alive(e)
        if not e then return false end
        local ok,v=pcall(entity.is_alive,e)
        return ok and v==true
    end
    local function me()
        local ok,p=pcall(entity.get_local_player)
        return ok and p or nil
    end
    local function speedOf(e)
        local ok,s=pcall(movement.get_speed,e)
        if ok and type(s)=="number" then return s end
        return 0
    end
    local function onGround(e)
        local ok,g=pcall(movement.is_grounded,e)
        if ok and type(g)=="boolean" then return g end
        return true
    end
    local function body(e)
        local ok,c=pcall(function() return e and e.Character end)
        if not ok or not c then return nil,nil end
        return c:FindFirstChild("HumanoidRootPart"),c:FindFirstChildOfClass("Humanoid")
    end
    local function held(code)
        if code==nil then return false end
        local ok,v=pcall(input.is_key_down,code)
        return ok and v==true
    end
    local function text(d,j)
        local q=d and d.options and d.options[j]
        if not q then return "" end
        if q.labels then return q.labels[q.value] or "" end
        return tostring(q.value)
    end
    local function weaponAllowed(d)
        local mode=text(d,4)
        if mode=="All weapons" then return true end
        local name=""
        pcall(function()
            local active=nil
            if weapon and weapon.get_active then active=weapon.get_active() end
            if type(active)=="table" then
                name=tostring(active.name or active.type or "")
            elseif active~=nil then
                name=tostring(active)
            end
        end)
        name=name:lower()
        local sniper=name:find("awp",1,true) or name:find("scout",1,true)
            or name:find("ssg",1,true) or name:find("sniper",1,true)
        if mode=="Snipers only" then return sniper~=nil end
        return sniper==nil
    end

    local function brake(player)
        local k=0.14
        local style=text(FX.autostop,2)
        if style=="Hard brake" then k=0.03 elseif style=="Soft slide" then k=0.45 end
        pcall(function()
            local hrp=body(player)
            if not hrp then return end
            local v=hrp.AssemblyLinearVelocity
            local vx,vz=v.X*k,v.Z*k
            if abs(vx)<0.25 then vx=0 end
            if abs(vz)<0.25 then vz=0 end
            hrp.AssemblyLinearVelocity=Vector3.new(vx,v.Y,vz)
        end)
    end

    local function peekVisible()
        local ok,res=pcall(function()
            local enemies=entity.get_enemies and entity.get_enemies()
            if not enemies or not (client.eye_position and trace and trace.line) then return false end
            local eye=client.eye_position()
            for _,e in ipairs(enemies) do
                if alive(e) then
                    local ok2,hp=pcall(entity.get_player_hitbox_position,e,"head")
                    if ok2 and hp then
                        local ok3,frac=pcall(trace.line,eye,hp)
                        if ok3 and (tonumber(frac) or 1)>=0.95 then return true end
                    end
                end
            end
            return false
        end)
        return ok and res==true
    end

    local function stopWanted(player,grounded)
        local d=FX.autostop
        if not d.value or cool>0 or not alive(player) or not grounded then return false end
        local sens=text(d,3)
        local thr=sens=="Strict (early stop)" and 55 or (sens=="Balanced" and 90 or 145)
        if speedOf(player)<=thr then return false end
        if not weaponAllowed(d) then return false end
        local trigger=text(d,1)
        local target=nil
        pcall(function()
            if rage and rage.get_target then target=rage.get_target() end
        end)
        if trigger=="On target" then
            return target~=nil and (tonumber(target.damage) or 0)>0
        elseif trigger=="Always on peek" then
            if target~=nil then return true end
            return peekVisible()
        end
        if not target then return false end
        local damage=tonumber(target.damage) or 0
        local chance=tonumber(target.hitchance)
        return damage>0 and (chance==nil or chance>=22)
    end

    function FX.hvhStep(dt)
        if not FX.autostop.value then
            if cool>0 then cool=0 end
            busting,stopNow=false,false
            return
        end
        if cool>0 then cool=cool-1 end
        local player=me()
        local now=clock()
        busting=false
        local grounded=player and onGround(player) or true
        stopNow=player~=nil and stopWanted(player,grounded) or false
        if stopNow then brake(player) end
        FX.stopNow=stopNow
    end
    pcall(function()
        for _,event in ipairs({"aim_fire","aim_hit","aim_miss"}) do
            client.set_event_callback(event,function()
                if FX.autostop.options[5].value then cool=3 end
            end)
        end
    end)
end

-- Авто-качество: мерим время кадра и при просадке режем дорогие шаги.
-- Отдельный тумблер Optimization для этого не нужен.
do
    local acc,frames,level,warm=0,0,0,0
    FX.quality=0
    function FX.govern(dt)
        -- Первые кадры после загрузки тяжёлые: не принимаем их за просадку.
        if warm<45 then warm=warm+1 return end
        acc=acc+dt frames=frames+1
        if frames<20 then return end
        local avg=acc/frames
        acc,frames=0,0
        if avg<=0 then return end
        local fps=1/avg
        local want=level
        if fps<42 then want=2
        elseif fps<52 then want=max(level,1)
        elseif fps>=58 then want=max(level-1,0) end
        FX.quality=want level=want
    end
end

local effectsPending=0
client.set_event_callback("paint",function(dt)
    if dead then return end
    if type(dt)~="number" or dt<=0 or dt~=dt then
        local ok,value=pcall(globals.frametime)
        dt=ok and type(value)=="number" and value>0 and value or 1/60
    end
    FX.safe("govern",FX.govern,dt)
    FX.pollMenu()
    if splash and not FX.safe("intro frame",splash,dt,false) then FX.closeIntro() end
    if nextMask<=#icons or loadPortrait or FX.loadSky or #FX.pending>0 then FX.loadMenuArt() end
    if opened or alpha>0 then
        FX.safe("menu frame",FX.menuFrame,dt,false)
    else
        FX.safe("theme",FX.advancePalette,dt,true)
    end
    FX.safe("combat",FX.combatStep,dt)
    FX.safe("hvh",FX.hvhStep,dt)
    FX.safe("clantag",FX.clanStep)
    FX.safe("wings",wingStep,dt)
    if FX.step then
        effectsPending=effectsPending+dt
        if FX.quality<2 or not FX.skipFrame then
            local pending=effectsPending
            effectsPending=0
            FX.safe("effects",FX.step,pending)
        end
    end
    FX.skipFrame=not FX.skipFrame
    if FX.drawHUD then FX.safe("HUD",FX.drawHUD,dt) end
end)
client.set_event_callback("shutdown",function()
    if dead then return end
    dead,opened=true,false
    cursor(false)
    FX.endCombat()
    if FX.clanClear then FX.safe("clantag cleanup",FX.clanClear) end
    if FX.dropHUD then FX.safe("HUD cleanup",FX.dropHUD) end
    wingClear()
    if FX.shutdown then FX.safe("effects cleanup",FX.shutdown) end
    FX.loadSky=nil
    splash=nil
    loadPortrait=nil
    saveTheme()
    if FX.pointerGui then pcall(function() FX.pointerGui:Destroy() end) end
    gui:Destroy()
    for _,ic in ipairs(icons) do
        if ic.texture then pcall(function() ic.texture:Destroy() end) end
    end
    if texture then pcall(function() texture:Destroy() end) end
end)
