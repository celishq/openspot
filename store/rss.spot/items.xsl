<xsl:stylesheet version="1.0" xmlns:xsl="http://www.w3.org/1999/XSL/Transform">
<xsl:output method="text" encoding="UTF-8"/>
<xsl:variable name="feed" select="normalize-space((/*/*[local-name()='channel']/*[local-name()='title'] | /*/*[local-name()='title'])[1])"/>
<xsl:template match="/">
<xsl:for-each select="(//*[local-name()='item'] | //*[local-name()='entry'])[position() &lt;= 20]">
<xsl:value-of select="$feed"/><xsl:text>&#9;</xsl:text>
<xsl:value-of select="normalize-space(*[local-name()='title'])"/><xsl:text>&#9;</xsl:text>
<xsl:choose>
<xsl:when test="*[local-name()='link'][@rel='alternate']/@href"><xsl:value-of select="normalize-space(*[local-name()='link'][@rel='alternate']/@href)"/></xsl:when>
<xsl:when test="*[local-name()='link']/@href"><xsl:value-of select="normalize-space(*[local-name()='link']/@href)"/></xsl:when>
<xsl:otherwise><xsl:value-of select="normalize-space(*[local-name()='link'])"/></xsl:otherwise>
</xsl:choose><xsl:text>&#9;</xsl:text>
<xsl:value-of select="normalize-space((*[local-name()='pubDate'] | *[local-name()='published'] | *[local-name()='updated'] | *[local-name()='date'])[1])"/><xsl:text>&#9;</xsl:text>
<xsl:value-of select="normalize-space(substring((*[local-name()='description'] | *[local-name()='summary'] | *[local-name()='content'])[1], 1, 4000))"/>
<xsl:text>&#10;</xsl:text>
</xsl:for-each>
</xsl:template>
</xsl:stylesheet>
