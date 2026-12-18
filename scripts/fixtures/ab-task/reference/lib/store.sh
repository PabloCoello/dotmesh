#!/usr/bin/env bash
# Implementación de referencia: demuestra que la suite oculta es alcanzable.
NOTES_FILE="${NOTES_FILE:-notas.txt}"

store_add() {
  local text="${1-}"; shift || true
  if [[ -z "${text//[[:space:]]/}" ]]; then echo "texto vacío" >&2; return 1; fi
  local seq=0 tags="" t
  [ -f "${NOTES_FILE}.seq" ] && seq=$(cat "${NOTES_FILE}.seq")
  seq=$((seq + 1))
  for t in "$@"; do
    case ",$tags," in *",$t,"*) ;; *) tags="${tags:+$tags,}$t" ;; esac
  done
  printf '%s\t%s\t%s\n' "$seq" "$text" "$tags" >> "$NOTES_FILE"
  printf '%s' "$seq" > "${NOTES_FILE}.seq"
  echo "$seq"
}

_store_rows() { [ -f "$NOTES_FILE" ] && cat "$NOTES_FILE"; return 0; }

_fmt() { # id texto tags
  if [ -n "$3" ]; then printf '%s: %s [%s]\n' "$1" "$2" "$3"; else printf '%s: %s\n' "$1" "$2"; fi
}

store_list() {
  local id text tags
  while IFS=$'\t' read -r id text tags; do _fmt "$id" "$text" "$tags"; done < <(_store_rows)
  return 0
}
