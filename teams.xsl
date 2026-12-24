<?xml version="1.0" encoding="UTF-8"?>
<!--
  XSLT 1.0 трансформация: teams.xml -> HTML (+ CSS от style.css).

  Параметри (подават се от js/app.js чрез XSLTProcessor.setParameter):
    sortBy   – name | founded | titles | capacity | points | position
    order    – ascending | descending
    champ    – код на първенство (празно = всички)
    city     – код на населено място (празно = всички)
    q        – текст за търсене (по име, прякор, град, треньор)
    fragment – 'yes' => само съдържанието на каталога (за вграждане в index.html);
               иначе пълна HTML страница (при директно отваряне на teams.xml).

  Ключовете (xsl:key) повтарят ключовете/референциите от teams.xsd и се
  използват за навигация по връзките: първенство -> сезон -> отбор ->
  стадион / треньор / град.
-->
<xsl:stylesheet version="1.0" xmlns:xsl="http://www.w3.org/1999/XSL/Transform">
  <xsl:output method="html" encoding="UTF-8" indent="yes" doctype-system="about:legacy-compat"/>

  <!-- Българско форматиране на числа: 17 688 -->
  <xsl:decimal-format name="bg" grouping-separator=" " decimal-separator=","/>

  <xsl:param name="sortBy" select="'name'"/>
  <xsl:param name="order" select="'ascending'"/>
  <xsl:param name="champ" select="''"/>
  <xsl:param name="city" select="''"/>
  <xsl:param name="q" select="''"/>
  <xsl:param name="fragment" select="'no'"/>

  <!-- ===== Ключове (съответстват на xs:key в teams.xsd) ===== -->
  <xsl:key name="city"         match="city"         use="@code"/>
  <xsl:key name="championship" match="championship" use="@code"/>
  <xsl:key name="stadium"      match="stadium"      use="@code"/>
  <xsl:key name="coach"        match="coach"        use="@code"/>
  <xsl:key name="team"         match="team"         use="@code"/>
  <!-- Съставен ключ (championship, year) -> сезон -->
  <xsl:key name="season"       match="season"       use="concat(@championship, '|', @year)"/>
  <!-- Съставен ключ (team, season) -> класиране / треньор -->
  <xsl:key name="standing"     match="standing"     use="concat(@team, '|', @season)"/>
  <xsl:key name="coaching"     match="coaching"     use="concat(@team, '|', @season)"/>
  <!-- Обратни връзки (референция -> всички, които сочат към ключа) -->
  <xsl:key name="teamsByStadium"   match="team"     use="@stadium"/>
  <xsl:key name="teamsByCity"      match="team"     use="@city"/>
  <xsl:key name="coachingsByTeam"  match="coaching" use="@team"/>
  <xsl:key name="coachingsByCoach" match="coaching" use="@coach"/>
  <xsl:key name="standingsBySeason" match="standing" use="concat(@championship, '|', @season)"/>

  <xsl:variable name="season" select="/catalog/@season"/>
  <xsl:variable name="upper" select="'АБВГДЕЖЗИЙКЛМНОПРСТУФХЦЧШЩЪЬЮЯABCDEFGHIJKLMNOPQRSTUVWXYZ'"/>
  <xsl:variable name="lower" select="'абвгдежзийклмнопрстуфхцчшщъьюяabcdefghijklmnopqrstuvwxyz'"/>
  <xsl:variable name="needle" select="translate(normalize-space($q), $upper, $lower)"/>

  <!-- Отборите, които минават през филтрите -->
  <xsl:variable name="selected" select="/catalog/teams/team[
      ($champ = '' or key('standing', concat(@code, '|', $season))/@championship = $champ)
      and ($city = '' or @city = $city)
      and ($needle = '' or contains(translate(concat(name, ' ', nickname, ' ',
              key('city', @city)/name, ' ',
              key('coach', key('coachingsByTeam', @code)/@coach)/name), $upper, $lower), $needle))]"/>

  <!-- ===================== Корен ===================== -->
  <xsl:template match="/">
    <xsl:choose>
      <xsl:when test="$fragment = 'yes'">
        <xsl:apply-templates select="catalog" mode="content"/>
      </xsl:when>
      <xsl:otherwise>
        <html lang="bg">
          <head>
            <meta charset="UTF-8"/>
            <meta name="viewport" content="width=device-width, initial-scale=1"/>
            <title><xsl:value-of select="catalog/info/title"/></title>
            <link rel="stylesheet" type="text/css" href="style.css"/>
          </head>
          <body>
            <header class="site-header">
              <h1><xsl:value-of select="catalog/info/title"/></h1>
              <p>Статичен изглед (XSLT в браузъра). За търсене, сортиране, графики и карта отворете
                <a href="index.html">интерактивния каталог</a>.</p>
            </header>
            <main><xsl:apply-templates select="catalog" mode="content"/></main>
            <xsl:apply-templates select="catalog/info"/>
          </body>
        </html>
      </xsl:otherwise>
    </xsl:choose>
  </xsl:template>

  <xsl:template match="catalog" mode="content">
    <div id="catalog">
      <p class="summary" role="status">
        Показани <strong><xsl:value-of select="count($selected)"/></strong>
        от <xsl:value-of select="count(teams/team)"/> отбора · сезон <xsl:value-of select="$season"/>
      </p>
      <section class="cards" aria-label="Отбори">
        <xsl:choose>
          <xsl:when test="$sortBy = 'founded'">
            <xsl:apply-templates select="$selected"><xsl:sort select="founded" data-type="number" order="{$order}"/></xsl:apply-templates>
          </xsl:when>
          <xsl:when test="$sortBy = 'titles'">
            <xsl:apply-templates select="$selected">
              <xsl:sort select="titles" data-type="number" order="{$order}"/>
              <xsl:sort select="name"/>
            </xsl:apply-templates>
          </xsl:when>
          <xsl:when test="$sortBy = 'capacity'">
            <xsl:apply-templates select="$selected"><xsl:sort select="key('stadium', @stadium)/capacity" data-type="number" order="{$order}"/></xsl:apply-templates>
          </xsl:when>
          <xsl:when test="$sortBy = 'points'">
            <xsl:apply-templates select="$selected">
              <xsl:sort select="key('standing', concat(@code, '|', $season))/@points" data-type="number" order="{$order}"/>
              <xsl:sort select="key('standing', concat(@code, '|', $season))/@position" data-type="number"/>
            </xsl:apply-templates>
          </xsl:when>
          <xsl:when test="$sortBy = 'position'">
            <!-- първо по ниво на първенството, после по позиция -->
            <xsl:apply-templates select="$selected">
              <xsl:sort select="key('championship', key('standing', concat(@code, '|', $season))/@championship)/level" data-type="number" order="{$order}"/>
              <xsl:sort select="key('standing', concat(@code, '|', $season))/@position" data-type="number" order="{$order}"/>
            </xsl:apply-templates>
          </xsl:when>
          <xsl:otherwise>
            <xsl:apply-templates select="$selected"><xsl:sort select="name" order="{$order}"/></xsl:apply-templates>
          </xsl:otherwise>
        </xsl:choose>
        <xsl:if test="not($selected)">
          <p class="empty">Няма отбори, отговарящи на избраните критерии.</p>
        </xsl:if>
      </section>

      <section id="navigation" class="panel">
        <h2>Първенства и класиране</h2>
        <xsl:apply-templates select="seasons/season[@year = $season]"/>
      </section>

      <div class="two-col">
        <section id="stadiums" class="panel">
          <h2>Стадиони</h2>
          <ul class="relations">
            <xsl:apply-templates select="stadiums/stadium"><xsl:sort select="capacity" data-type="number" order="descending"/></xsl:apply-templates>
          </ul>
        </section>
        <section id="coaches" class="panel">
          <h2>Треньори</h2>
          <ul class="relations">
            <xsl:apply-templates select="coaches/coach"><xsl:sort select="name"/></xsl:apply-templates>
          </ul>
        </section>
      </div>
    </div>
  </xsl:template>

  <!-- ===================== Карта на отбор ===================== -->
  <xsl:template match="team">
    <xsl:variable name="st" select="key('standing', concat(@code, '|', $season))"/>
    <xsl:variable name="stadium" select="key('stadium', @stadium)"/>
    <xsl:variable name="logo">
      <xsl:choose>
        <!-- Основен път: URI на неанализирания entity от DTD подмножеството -->
        <xsl:when test="string(unparsed-entity-uri(@logo)) != ''"><xsl:value-of select="unparsed-entity-uri(@logo)"/></xsl:when>
        <!-- Резервен път: процесори, които не предават DTD (напр. полифил чрез DOM сериализация) -->
        <xsl:otherwise><xsl:value-of select="concat('images/', @logo, '.png')"/></xsl:otherwise>
      </xsl:choose>
    </xsl:variable>

    <article class="card" id="team-{@code}"
             data-code="{@code}" data-name="{name}" data-city="{@city}"
             data-points="{$st/@points}" data-titles="{titles}"
             data-capacity="{$stadium/capacity}" data-founded="{founded}">
      <img class="logo" src="{$logo}" alt="Емблема на {name}" loading="lazy"/>
      <div class="card-body">
        <h3>
          <xsl:value-of select="name"/>
          <xsl:if test="nickname"><xsl:text> </xsl:text><span class="nick">„<xsl:value-of select="nickname"/>“</span></xsl:if>
        </h3>
        <xsl:apply-templates select="$st" mode="badge"/>
        <dl>
          <dt>Основан</dt><dd><xsl:value-of select="founded"/> г.</dd>
          <dt>Град</dt><dd><a href="#map" class="city-link" data-city="{@city}"><xsl:value-of select="key('city', @city)/name"/></a></dd>
          <dt>Цветове</dt>
          <dd class="colors">
            <xsl:for-each select="colors/color">
              <span class="swatch" style="background:{@hex}" title="{.}"></span>
              <xsl:value-of select="."/><xsl:if test="position() != last()">, </xsl:if>
            </xsl:for-each>
          </dd>
          <dt>Титли</dt><dd><xsl:value-of select="titles"/></dd>
          <dt>Стадион</dt>
          <dd><a href="#stadium-{@stadium}"><xsl:value-of select="$stadium/name"/></a>
            (<xsl:value-of select="format-number($stadium/capacity, '# ##0', 'bg')"/> места)</dd>
          <dt>Първенство</dt>
          <dd><a href="#season-{$st/@championship}"><xsl:value-of select="key('championship', $st/@championship)/name"/></a></dd>
          <dt>Класиране</dt>
          <dd><xsl:value-of select="$st/@position"/>. място · <xsl:value-of select="$st/@points"/> т. от <xsl:value-of select="$st/@played"/> мача</dd>
          <dt>Треньор</dt>
          <dd>
            <xsl:for-each select="key('coachingsByTeam', @code)">
              <xsl:sort select="@season" order="descending"/>
              <a href="#coach-{@coach}"><xsl:value-of select="key('coach', @coach)/name"/></a>
              <span class="muted"> (<xsl:value-of select="@season"/><xsl:if test="@role = 'caretaker'">, временно</xsl:if>)</span>
              <xsl:if test="position() != last()"><br/></xsl:if>
            </xsl:for-each>
          </dd>
        </dl>
        <p class="desc"><xsl:value-of select="description"/></p>
      </div>
    </article>
  </xsl:template>

  <xsl:template match="standing" mode="badge">
    <xsl:choose>
      <xsl:when test="@status = 'champion'"><span class="badge champion">Шампион <xsl:value-of select="@season"/></span></xsl:when>
      <xsl:when test="@status = 'relegated'"><span class="badge relegated">Изпада</span></xsl:when>
      <xsl:when test="@status = 'playoff'"><span class="badge playoff">Оцелява след бараж</span></xsl:when>
      <xsl:when test="@status = 'promoted'"><span class="badge promoted">Влиза в по-горна лига</span></xsl:when>
    </xsl:choose>
  </xsl:template>

  <!-- ===================== Навигация: първенство -> сезон -> отбори ===================== -->
  <xsl:template match="season">
    <xsl:variable name="ch" select="key('championship', @championship)"/>
    <div class="season" id="season-{@championship}">
      <h3><xsl:value-of select="$ch/name"/> <span class="muted"> · ниво <xsl:value-of select="$ch/level"/> · <xsl:value-of select="@year"/> · <xsl:value-of select="@teams"/> отбора</span></h3>
      <xsl:if test="@champion">
        <p>Шампион: <a href="#team-{@champion}"><xsl:value-of select="key('team', @champion)/name"/></a></p>
      </xsl:if>
      <table class="standings">
        <caption class="visually-hidden">Класиране на отборите от каталога в <xsl:value-of select="$ch/name"/></caption>
        <thead><tr><th scope="col" class="num">Място</th><th scope="col">Отбор</th><th scope="col" class="num">Мачове</th><th scope="col" class="num">Точки</th><th scope="col">Треньор</th></tr></thead>
        <tbody>
          <xsl:for-each select="key('standingsBySeason', concat(@championship, '|', @year))">
            <xsl:sort select="@position" data-type="number"/>
            <xsl:variable name="c" select="key('coaching', concat(@team, '|', @season))"/>
            <tr>
              <td class="num"><xsl:value-of select="@position"/></td>
              <td><a href="#team-{@team}"><xsl:value-of select="key('team', @team)/name"/></a></td>
              <td class="num"><xsl:value-of select="@played"/></td>
              <td class="num"><xsl:value-of select="@points"/></td>
              <td><a href="#coach-{$c/@coach}"><xsl:value-of select="key('coach', $c/@coach)/name"/></a></td>
            </tr>
          </xsl:for-each>
        </tbody>
      </table>
    </div>
  </xsl:template>

  <!-- Стадион -> отбори (обратна връзка по keyref teamStadiumRef) -->
  <xsl:template match="stadium">
    <li id="stadium-{@code}">
      <strong><xsl:value-of select="name"/></strong>
      <span class="muted"> · <xsl:value-of select="key('city', @city)/name"/> · <xsl:value-of select="format-number(capacity, '# ##0', 'bg')"/> места</span>
      <br/>Домакин на:
      <xsl:for-each select="key('teamsByStadium', @code)">
        <a href="#team-{@code}"><xsl:value-of select="name"/></a><xsl:if test="position() != last()">, </xsl:if>
      </xsl:for-each>
    </li>
  </xsl:template>

  <!-- Треньор -> отбори по сезони (обратна връзка по keyref coachingCoachRef) -->
  <xsl:template match="coach">
    <li id="coach-{@code}">
      <strong><xsl:value-of select="name"/></strong>
      <span class="muted"> · <xsl:value-of select="nationality"/></span>
      <br/>
      <xsl:for-each select="key('coachingsByCoach', @code)">
        <a href="#team-{@team}"><xsl:value-of select="key('team', @team)/name"/></a>
        <span class="muted"> (<xsl:value-of select="@season"/>)</span><xsl:if test="position() != last()">, </xsl:if>
      </xsl:for-each>
    </li>
  </xsl:template>

  <xsl:template match="info">
    <footer class="site-footer">
      Източници:
      <xsl:for-each select="source">
        <a href="{@href}"><xsl:value-of select="."/></a><xsl:if test="position() != last()"> · </xsl:if>
      </xsl:for-each>
      · Последна актуализация: <xsl:value-of select="updated"/>
    </footer>
  </xsl:template>
</xsl:stylesheet>
