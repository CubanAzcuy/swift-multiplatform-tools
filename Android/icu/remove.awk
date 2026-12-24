# The items that go from ICU's data, out of the list of all of them (icupkg -l), one a line. keep=" en de " are the
# languages kept. Used by compose-android and make-english.sh.
{ n = split($0, p, "/"); f = p[n]; drop = 0 }
f ~ /^[a-z][a-z][a-z]?(_[A-Za-z0-9_]*)?\.res$/ { l = f; sub(/[_.].*/, "", l); drop = index(keep, " " l " ") == 0 }
f ~ /\.(cnv|spp|cfu)$/ || f == "cnvalias.icu" || f == "unames.icu" || p[1] == "translit" { drop = 1 }
f == "cjdict.dict" { drop = keep !~ / (ja|zh|ko|yue) / }
f == "thaidict.dict" { drop = keep !~ / th / }
f == "laodict.dict" { drop = keep !~ / lo / }
f == "khmerdict.dict" { drop = keep !~ / km / }
f == "burmesedict.dict" { drop = keep !~ / my / }
drop
