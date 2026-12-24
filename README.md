# Каталог на футболни отбори (тема 41)

Курсов проект по „XML технологии за семантичен Уеб“, ФМИ, 2026/2027.

> Каталог на футболни отбори, базиран на XML документи с текстово и графично съдържание.
> Графичното съдържание е представено чрез XML entities, връзките – чрез (съставни) ключове
> и референции, валидацията – чрез XML Schema, а представянето – в HTML браузер чрез CSS и XSLT,
> със сортиране по няколко признака.

## Стартиране

```sh
./serve.sh          # http://localhost:8000/
```

Отворете `http://localhost:8000/` (`index.html`). Нужен е локален уеб сървър, защото браузърите
забраняват AJAX заявки към `file://`. **Няма build стъпка** – XSLT трансформацията се изпълнява в браузъра.

## Валидация и тестове

```sh
./validate.sh
```

Валидира `teams.xml` спрямо `teams.xsd`, проверява, че всеки документ в `tests/invalid-*.xml`
се отхвърля (непознат стадион, дублиран код, несъществуващ сезон, дублиран треньор за сезон,
дублирана позиция, недеклариран entity за лого, грешен формат на сезон), и изпълнява XSLT с `xsltproc`.

## Файлове

| Файл | Роля |
|---|---|
| `teams.xml` | Данни. DTD подмножеството декларира NOTATION, неанализирани entities за логата (`images/*.png`) и текстови entities (`&season;`, `&lg1;`, …). |
| `teams.xsd` | XML Schema: типове, ограничения, `xs:key` / `xs:keyref` / `xs:unique`, съставни ключове. |
| `teams.xsl` | XSLT 1.0 → HTML. Сортиране и филтриране чрез параметри; навигация по връзките с `xsl:key`. |
| `style.css` | Стилове на генерирания HTML (светла и тъмна тема). |
| `index.html`, `js/app.js` | Интерактивен каталог: AJAX зареждане, `XSLTProcessor` с параметри, D3.js диаграма, Leaflet карта. |
| `lib/` | Локални копия на D3.js 7.9, Leaflet 1.9.4 и xslt-polyfill (за браузъри без XSLT). |
| `tests/` | Невалидни документи за негативни тестове на схемата. |

## Модел на данните и връзки

```
city ──< stadium ──< team >── city
championship ──< season(championship, year) ──< standing(team, season) >── team
coach ──< coaching(team, season) >── team
season/@champion ──> team
```

| Ограничение | Вид | Полета |
|---|---|---|
| `cityKey`, `championshipKey`, `stadiumKey`, `coachKey`, `teamKey` | `xs:key` | `@code` |
| `seasonKey` | съставен `xs:key` | `@championship`, `@year` |
| `standingKey` | съставен `xs:key` | `@team`, `@season` |
| `coachingKey` | съставен `xs:key` | `@team`, `@season` |
| `standingPositionUnique` | съставен `xs:unique` | `@championship`, `@season`, `@position` |
| `standingSeasonRef` | съставен `xs:keyref` → `seasonKey` | `@championship`, `@season` |
| `teamStadiumRef`, `teamCityRef`, `stadiumCityRef`, `standingTeamRef`, `coachingTeamRef`, `coachingCoachRef`, `seasonChampionshipRef`, `seasonChampionRef` | `xs:keyref` | съответният атрибут |

`team/@logo` е от тип `xs:ENTITY` – схемата проверява, че стойността е име на деклариран неанализиран entity.

## Браузъри

* **Safari, Firefox** – вграден `XSLTProcessor`; `teams.xml` може да се отвори и директно (статичен изглед чрез `<?xml-stylesheet?>`).
* **Chrome 155+** – вграденият XSLT е премахнат. `index.html` автоматично зарежда `lib/xslt-polyfill.min.js`
  (libxslt/libxml2, компилирани до WebAssembly) и използва същия `teams.xsl`. Директното отваряне на `teams.xml` в Chrome не се поддържа.
* Полифилът сериализира DOM-а и губи DTD подмножеството, затова `unparsed-entity-uri()` връща празен низ;
  `teams.xsl` тогава използва резервен път `images/<entity>.png`.

## Източници на данни

Класиране, треньори и стадиони за сезон 2025/2026 – Уикипедия (страници на Първа и Втора професионална
футболна лига 2025–26, списък на шампионите на България). Емблемите са собственост на съответните клубове
и се използват с образователна цел.
