#!/bin/sh
# Валидира teams.xml спрямо teams.xsd и проверява, че невалидните тестови
# документи в tests/ се отхвърлят от схемата (ключове, референции, типове).
# --noent: libxml2 изисква entities да са заместени преди XSD валидация.
cd "$(dirname "$0")" || exit 1
fail=0

echo "== Валиден документ"
if xmllint --noout --noent --schema teams.xsd teams.xml; then :; else fail=1; fi

echo "== Невалидни документи (трябва да бъдат отхвърлени)"
for f in tests/invalid-*.xml; do
  out=$(xmllint --noout --noent --schema teams.xsd "$f" 2>&1)
  if [ $? -eq 0 ]; then
    echo "ГРЕШКА: $f беше приет, а не трябва"; fail=1
  else
    echo "OK   $f"
    echo "$out" | grep -E "error" | head -1 | sed 's/^/     -> /'
  fi
done

echo "== XSLT трансформация"
if xsltproc --stringparam fragment yes teams.xsl teams.xml > /dev/null; then echo "OK   teams.xsl"; else fail=1; fi

[ $fail -eq 0 ] && echo "Всички проверки минаха успешно." || echo "Има неуспешни проверки."
exit $fail
