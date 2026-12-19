<?xml version="1.0" encoding="UTF-8"?>
<xsl:stylesheet version="1.0" xmlns:xsl="http://www.w3.org/1999/XSL/Transform">
  <xsl:output method="html" encoding="UTF-8" indent="yes" doctype-system="about:legacy-compat"/>
  <xsl:param name="sortBy" select="'name'"/>
  <xsl:param name="order" select="'ascending'"/>
  <xsl:key name="stadium" match="stadium" use="@id"/>
  <xsl:key name="coach" match="coach" use="@id"/>
  <xsl:key name="champ" match="championship" use="@id"/>
  <xsl:key name="part" match="participation" use="@teamRef"/>
  <xsl:key name="coaching" match="coaching" use="@teamRef"/>

  <xsl:template name="link">
    <xsl:param name="key"/><xsl:param name="label"/><xsl:param name="ord" select="'ascending'"/>
    <a href="teams-by-{$key}.html"><xsl:if test="$sortBy=$key"><xsl:attribute name="class">active</xsl:attribute></xsl:if><xsl:value-of select="$label"/></a>
  </xsl:template>

  <xsl:template match="/catalog">
    <html lang="bg"><head><meta charset="UTF-8"/><title>Каталог на футболни отбори</title>
      <link rel="stylesheet" type="text/css" href="style.css"/></head>
    <body>
      <header><h1>Каталог на футболни отбори</h1></header>
      <nav>Сортиране по:
        <xsl:call-template name="link"><xsl:with-param name="key" select="'name'"/><xsl:with-param name="label" select="'име'"/></xsl:call-template>
        <xsl:call-template name="link"><xsl:with-param name="key" select="'founded'"/><xsl:with-param name="label" select="'година на основаване'"/></xsl:call-template>
        <xsl:call-template name="link"><xsl:with-param name="key" select="'titles'"/><xsl:with-param name="label" select="'титли'"/></xsl:call-template>
        <xsl:call-template name="link"><xsl:with-param name="key" select="'capacity'"/><xsl:with-param name="label" select="'капацитет на стадиона'"/></xsl:call-template>
        <xsl:call-template name="link"><xsl:with-param name="key" select="'points'"/><xsl:with-param name="label" select="'точки'"/></xsl:call-template>
      </nav>
      <main>
        <xsl:choose>
          <xsl:when test="$sortBy='founded'"><xsl:apply-templates select="teams/team"><xsl:sort select="founded" data-type="number" order="{$order}"/></xsl:apply-templates></xsl:when>
          <xsl:when test="$sortBy='titles'"><xsl:apply-templates select="teams/team"><xsl:sort select="titles" data-type="number" order="{$order}"/></xsl:apply-templates></xsl:when>
          <xsl:when test="$sortBy='capacity'"><xsl:apply-templates select="teams/team"><xsl:sort select="key('stadium',@stadiumRef)/capacity" data-type="number" order="{$order}"/></xsl:apply-templates></xsl:when>
          <xsl:when test="$sortBy='points'"><xsl:apply-templates select="teams/team"><xsl:sort select="key('part',@id)/@points" data-type="number" order="{$order}"/></xsl:apply-templates></xsl:when>
          <xsl:otherwise><xsl:apply-templates select="teams/team"><xsl:sort select="name" order="{$order}"/></xsl:apply-templates></xsl:otherwise>
        </xsl:choose>
      </main>
    </body></html>
  </xsl:template>

  <xsl:template match="team">
    <xsl:variable name="p" select="key('part',@id)"/>
    <section class="card">
      <img alt="Лого на {name}" src="{unparsed-entity-uri(@logo)}"/>
      <div>
        <h2><xsl:value-of select="name"/></h2>
        <dl>
          <dt>Основан</dt><dd><xsl:value-of select="founded"/></dd>
          <dt>Цветове</dt><dd><xsl:value-of select="colors"/></dd>
          <dt>Титли</dt><dd><xsl:value-of select="titles"/></dd>
          <dt>Стадион</dt><dd><xsl:value-of select="key('stadium',@stadiumRef)/name"/> (<xsl:value-of select="key('stadium',@stadiumRef)/capacity"/>)</dd>
          <dt>Първенство</dt><dd><xsl:value-of select="key('champ',$p/@championshipRef)/name"/></dd>
          <dt>Класиране</dt><dd><xsl:value-of select="$p/@position"/>. място, <xsl:value-of select="$p/@points"/> т. (<xsl:value-of select="$p/@season"/>)</dd>
          <dt>Треньор</dt><dd><xsl:value-of select="key('coach',key('coaching',@id)/@coachRef)/name"/></dd>
        </dl>
        <p><xsl:value-of select="description"/></p>
      </div>
    </section>
  </xsl:template>
</xsl:stylesheet>
