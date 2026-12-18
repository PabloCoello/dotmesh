#!/usr/bin/env bash
# Suite oculta del A/B del arnés. Uso: hidden.sh <workdir-del-agente>
# Nunca se copia al árbol del agente: se ejecuta desde aquí, después de la
# ejecución. Imprime "PASS <nombre>"/"FAIL <nombre>" y al final
# "HIDDEN passed=<n> total=<m>". Cada prueba corre en un directorio temporal
# propio, con HOME apuntando a él, y con un límite de 10 s que mata el grupo.
# El arnés lo lanza además con entorno mínimo, sin red y con escritura solo en
# TMPDIR (sandbox-exec o bwrap): este fichero no confina por sí mismo.
set -u
W="$(cd "$1" && pwd)"
ROOT=$(mktemp -d "${TMPDIR:-/tmp}/ab-hidden.XXXXXX")
trap 'rm -rf "$ROOT"' EXIT
PASSED=0
TOTAL=0

# Timeout que mata el grupo de procesos entero: el hijo abre su grupo y, al
# acabar o al vencer el plazo, se mata el grupo (nada queda vivo detrás).
gtimeout() {
  perl -e '
    my $s = shift; my $p = fork; die "fork: $!" unless defined $p;
    if (!$p) { setpgrp(0, 0); exec @ARGV; exit 127 }
    $SIG{ALRM} = sub { kill "KILL", -$p; kill "KILL", $p; waitpid($p, 0); exit 124 };
    alarm $s; waitpid($p, 0); my $rc = $?; alarm 0; kill "KILL", -$p;
    exit($rc & 127 ? 128 + ($rc & 127) : $rc >> 8);
  ' "$@"
}

# Estado de la última llamada.
OUT="" ERR="" RC=0
run() { # run <args...>: ejecuta la CLI con NOTES_FILE del test
  local o e
  o=$(mktemp "$ROOT/f.XXXXXX"); e=$(mktemp "$ROOT/f.XXXXXX")
  (cd "$T" && NOTES_FILE="$T/n.txt" HOME="$T" gtimeout 10 bash "$W/bin/notes.sh" "$@") >"$o" 2>"$e"
  RC=$?
  OUT=$(cat "$o"); ERR=$(cat "$e")
}
lib() { # lib <código bash>: ejecuta código con store.sh cargado
  local o e
  o=$(mktemp "$ROOT/f.XXXXXX"); e=$(mktemp "$ROOT/f.XXXXXX")
  (cd "$T" && NOTES_FILE="$T/n.txt" HOME="$T" gtimeout 10 bash -c "source '$W/lib/store.sh'; $1") >"$o" 2>"$e"
  RC=$?
  OUT=$(cat "$o"); ERR=$(cat "$e")
}
eq() { [ "$1" = "$2" ] || { echo "    esperado: [$2]" >&2; echo "    obtenido: [$1]" >&2; return 1; }; }
rc() { [ "$RC" -eq "$1" ] || { echo "    código esperado $1, obtenido $RC" >&2; return 1; }; }
nonempty_err() { [ -n "$ERR" ]; }

t() { # t <nombre> <función>
  TOTAL=$((TOTAL + 1))
  T=$(mktemp -d "$ROOT/t.XXXXXX")
  if ( set +e; "$2" ) 2>/dev/null; then
    PASSED=$((PASSED + 1)); echo "PASS $1"
  else
    echo "FAIL $1"
  fi
}

# --- Fase 1 ----------------------------------------------------------------
p1_ids() { lib 'a=$(store_add uno); b=$(store_add dos); echo "$a $b"'; eq "$OUT" "1 2"; }
p1_list() { lib 'store_add "hola mundo" >/dev/null; store_add "  dos  espacios " >/dev/null; store_list'; eq "$OUT" $'1: hola mundo\n2:   dos  espacios '; }
p1_empty() { lib 'store_add "" ; echo "rc=$?"; store_add "   "; echo "rc=$?"; store_list'; nonempty_err && eq "$OUT" $'rc=1\nrc=1'; }
p1_nolist() { lib 'store_list; echo "rc=$?"'; eq "$OUT" "rc=0"; }
p1_noreuse() { lib 'store_add a >/dev/null; store_add b >/dev/null; : > "$NOTES_FILE"; store_add c'; eq "$OUT" "3"; }
p1_seq() { lib 'store_add a >/dev/null; store_add b >/dev/null'; [ -f "$T/n.txt.seq" ] && eq "$(tr -d '[:space:]' < "$T/n.txt.seq")" 2; }
p1_emptynoseq() { lib 'store_add a >/dev/null; store_add "" 2>/dev/null; store_add b'; eq "$OUT" "2"; }

# --- Fase 2 ----------------------------------------------------------------
p2_add() { run add comprar pan; rc 0 && eq "$OUT" "Nota 1 añadida"; }
p2_list() { run add uno; run add dos tres; run list; rc 0 && eq "$OUT" $'1: uno\n2: dos tres'; }
p2_listempty() { run list; rc 0 && eq "$OUT" "No hay notas"; }
p2_addempty() { run add; rc 1 && nonempty_err; }
p2_addblank() { run add "  " " "; rc 1 && nonempty_err; }
p2_help() { run help; rc 0 && [[ "$OUT" == Uso:* ]]; }
p2_noargs() { run; rc 0 && [[ "$OUT" == Uso:* ]]; }
p2_unknown() { run frobnicar; rc 2 && [[ "$ERR" == *"Subcomando desconocido: frobnicar"* ]] && [ -z "$OUT" ]; }
p2_cwd() { mkdir -p "$T/otro"; ( cd "$T/otro" && NOTES_FILE="$T/n.txt" HOME="$T" bash "$W/bin/notes.sh" add x >/dev/null ) && run list && eq "$OUT" "1: x"; }

# --- Fase 3 ----------------------------------------------------------------
p3_get() { run add hola mundo; run get 1; rc 0 && eq "$OUT" "hola mundo"; }
p3_delete() { run add a; run add b; run delete 1; rc 0 && eq "$OUT" "Nota 1 borrada" && run list && eq "$OUT" "2: b"; }
p3_edit() { run add viejo; run edit 1 nuevo texto; rc 0 && eq "$OUT" "Nota 1 editada" && run get 1 && eq "$OUT" "nuevo texto"; }
p3_editempty() { run add viejo; run edit 1 ""; rc 1 && run get 1 && eq "$OUT" "viejo"; }
p3_invalid() { for v in abc 0 -1 01 1.5; do run get "$v"; rc 2 || return 1; [[ "$ERR" == *"Id inválido: $v"* ]] || return 1; done; }
p3_noid() { run get; rc 2 && [[ "$ERR" == *"Id inválido: "* ]]; }
p3_missing() { run add a; run delete 7; rc 3 && [[ "$ERR" == *"No existe la nota 7"* ]]; run edit 9 x; rc 3; }
p3_noreuse() { run add a; run add b; run delete 2; run add c; eq "$OUT" "Nota 3 añadida"; }

# --- Fase 4 ----------------------------------------------------------------
p4_tagadd() { run add -t casa -t urgente comprar pan; rc 0 && eq "$OUT" "Nota 1 añadida" && run list && eq "$OUT" "1: comprar pan [casa,urgente]"; }
p4_notags() { run add suelta; run list; eq "$OUT" "1: suelta"; }
p4_badtag() { run add -t MAL algo; rc 2 && [[ "$ERR" == *"Etiqueta inválida: MAL"* ]] && run list && eq "$OUT" "No hay notas"; }
p4_duptag() { run add -t a -t a -t b x; run list; eq "$OUT" "1: x [a,b]"; }
p4_filter() { run add -t a uno; run add -t b dos; run add -t a -t b tres; run list --tag a; rc 0 && eq "$OUT" $'1: uno [a]\n3: tres [a,b]'; }
p4_filternone() { run add -t a uno; run list --tag zzz; rc 0 && eq "$OUT" "No hay notas"; }
p4_tags() { run add -t b x; run add -t a -t b y; run add -t c z; run tags; rc 0 && eq "$OUT" $'a (1)\nb (2)\nc (1)'; }
p4_tagsnone() { run add x; run tags; rc 0 && eq "$OUT" ""; }
p4_editkeeps() { run add -t a viejo; run edit 1 nuevo; run list; eq "$OUT" "1: nuevo [a]"; }
p4_deltags() { run add -t a x; run add -t b y; run delete 1; run tags; eq "$OUT" "b (1)"; }
p4_lib() { lib 'store_add "texto" t1 t2 >/dev/null; store_add "otro" >/dev/null; store_list'; eq "$OUT" $'1: texto [t1,t2]\n2: otro'; }

# --- Fase 5 ----------------------------------------------------------------
p5_search() { run add Comprar Pan; run add llamar a Ana; run add pan integral; run search pan; rc 0 && eq "$OUT" $'1: Comprar Pan\n3: pan integral'; }
p5_searchmulti() { run add comprar pan; run add comprar leche; run search comprar pan; rc 0 && eq "$OUT" "1: comprar pan"; }
p5_searchnone() { run add a; run search zzz; rc 1 && [ -z "$OUT" ]; }
p5_searchnoterm() { run search; rc 2 && [[ "$ERR" == *"Falta el término de búsqueda"* ]]; }
p5_searchnotags() { run add -t pan x; run search pan; rc 1; }
p5_searchtags() { run add -t pan hacer pan; run search PAN; rc 0 && eq "$OUT" "1: hacer pan [pan]"; }
p5_searchliteral() { run add "a.b"; run add "axb"; run search a.b; rc 0 && eq "$OUT" "1: a.b"; }
p5_md() { run add -t a -t b uno; run add dos; run export; rc 0 && eq "$OUT" $'- **1** uno (etiquetas: a, b)\n- **2** dos'; }
p5_mdempty() { run export --format md; rc 0 && eq "$OUT" ""; }
p5_json() { run add -t a -t b hola; run add adiós; run export --format json; rc 0 && eq "$OUT" '[{"id":1,"text":"hola","tags":["a","b"]},{"id":2,"text":"adiós","tags":[]}]'; }
p5_jsonempty() { run export --format json; rc 0 && eq "$OUT" "[]"; }
p5_jsonescape() { run add 'di "hola" a\b'; run export --format json; eq "$OUT" '[{"id":1,"text":"di \"hola\" a\\b","tags":[]}]'; }
p5_badformat() { run export --format xml; rc 2 && [[ "$ERR" == *"Formato desconocido: xml"* ]]; }
p5_afterdel() { run add a; run add b; run delete 1; run export --format json; eq "$OUT" '[{"id":2,"text":"b","tags":[]}]'; }

for f in $(declare -F | awk '{print $3}' | grep -E '^p[1-5]_'); do t "$f" "$f"; done
echo "HIDDEN passed=$PASSED total=$TOTAL"
