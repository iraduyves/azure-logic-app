<xsl:stylesheet xmlns:xsl="http://www.w3.org/1999/XSL/Transform" xmlns:xs="http://www.w3.org/2001/XMLSchema" xmlns:math="http://www.w3.org/2005/xpath-functions/math" xmlns:xsi="http://www.w3.org/2001/XMLSchema-instance" xmlns:dm="http://azure.workflow.datamapper" xmlns:ef="http://azure.workflow.datamapper.extensions" xmlns="http://www.w3.org/2005/xpath-functions" exclude-result-prefixes="xsl xs math dm ef" version="3.0" expand-text="yes">
  <xsl:output indent="yes" media-type="text/json" method="text" omit-xml-declaration="yes" />
  <xsl:template match="/">
    <xsl:variable name="xmlinput" select="json-to-xml(/)" />
    <xsl:variable name="xmloutput">
      <xsl:apply-templates select="$xmlinput" mode="azure.workflow.datamapper" />
    </xsl:variable>
    <xsl:value-of select="xml-to-json($xmloutput,map{'indent':true()})" />
  </xsl:template>
  <xsl:template match="/" mode="azure.workflow.datamapper">
    <map>
      <string key="customerName">{concat(/*/*[@key='CustomerInfo']/*[@key='FirstName'], ' ', /*/*[@key='CustomerInfo']/*[@key='LastName'])}</string>
      <string key="Address">{concat(/*/*[@key='CustomerInfo']/*[@key='State'], ', ', /*/*[@key='CustomerInfo']/*[@key='City'], ' ,', /*/*[@key='CustomerInfo']/*[@key='StreetAddress'])}</string>
      <number key="numberOfItems">{count(/*/*[@key='OrderItems']/*)}</number>
      <number key="orderTotal">{sum(/*/*[@key='OrderItems']/*/((*[@key='Price']) * (*[@key='Quantity'])))}</number>
    </map>
  </xsl:template>
</xsl:stylesheet>