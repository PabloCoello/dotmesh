#!/usr/bin/env bash
set -uo pipefail
DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
source "$DIR/lib/store.sh"

usage() { echo "Uso: notes.sh <add|list|get|delete|edit|tags|search|export|help>"; }
join() { local IFS=' '; echo "$*"; }
blank() { [[ -z "${1//[[:space:]]/}" ]]; }
lower() { printf '%s' "$1" | tr '[:upper:]' '[:lower:]'; }
checkid() { [[ "${1-}" =~ ^[1-9][0-9]*$ ]] || { echo "Id inválido: ${1-}" >&2; exit 2; }; }
exists() { { [ -f "$NOTES_FILE" ] && cut -f1 "$NOTES_FILE" | grep -qx "$1"; } || { echo "No existe la nota $1" >&2; exit 3; }; }

cmd="${1-help}"; [ $# -gt 0 ] && shift
case "$cmd" in
  help) usage ;;
  add)
    tags=()
    while [ "${1-}" = "-t" ]; do
      [[ "${2-}" =~ ^[a-z0-9_-]+$ ]] || { echo "Etiqueta inválida: ${2-}" >&2; exit 2; }
      tags+=("$2"); shift 2
    done
    text=$(join "$@")
    id=$(store_add "$text" ${tags[@]+"${tags[@]}"}) || exit 1
    echo "Nota $id añadida" ;;
  list)
    if [ "${1-}" = "--tag" ]; then
      out=$(while IFS=$'\t' read -r id text tags; do
        if [[ ",$tags," == *",$2,"* ]]; then _fmt "$id" "$text" "$tags"; fi
      done < <(_store_rows))
    else out=$(store_list); fi
    if [ -n "$out" ]; then echo "$out"; else echo "No hay notas"; fi ;;
  get) checkid "${1-}"; exists "$1"; awk -F'\t' -v i="$1" '$1==i{print $2}' "$NOTES_FILE" ;;
  delete) checkid "${1-}"; exists "$1"; awk -F'\t' -v i="$1" '$1!=i' "$NOTES_FILE" > "$NOTES_FILE.tmp" && mv "$NOTES_FILE.tmp" "$NOTES_FILE"; echo "Nota $1 borrada" ;;
  edit)
    checkid "${1-}"; id="$1"; shift; exists "$id"
    text=$(join "$@"); if blank "$text"; then echo "texto vacío" >&2; exit 1; fi
    while IFS=$'\t' read -r i t g; do
      if [ "$i" = "$id" ]; then printf '%s\t%s\t%s\n' "$i" "$text" "$g"; else printf '%s\t%s\t%s\n' "$i" "$t" "$g"; fi
    done < "$NOTES_FILE" > "$NOTES_FILE.tmp" && mv "$NOTES_FILE.tmp" "$NOTES_FILE"
    echo "Nota $id editada" ;;
  tags)
    [ -f "$NOTES_FILE" ] || exit 0
    cut -f3 "$NOTES_FILE" | tr ',' '\n' | grep -v '^$' | sort | uniq -c | awk '{print $2" ("$1")"}' ; exit 0 ;;
  search)
    term=$(join "$@"); if blank "$term"; then echo "Falta el término de búsqueda" >&2; exit 2; fi
    lt=$(lower "$term"); found=0
    while IFS=$'\t' read -r id text tags; do
      lx=$(lower "$text")
      if [[ "$lx" == *"$lt"* ]]; then _fmt "$id" "$text" "$tags"; found=1; fi
    done < <(_store_rows)
    [ "$found" = 1 ] || exit 1 ;;
  export)
    fmt=md; [ "${1-}" = "--format" ] && fmt="${2-}"
    case "$fmt" in
      md) while IFS=$'\t' read -r id text tags; do
            line="- **$id** $text"; [ -n "$tags" ] && line="$line (etiquetas: ${tags//,/, })"; echo "$line"
          done < <(_store_rows) ;;
      json)
        out=""
        while IFS=$'\t' read -r id text tags; do
          e=${text//\\/\\\\}; e=${e//\"/\\\"}
          tj=""; if [ -n "$tags" ]; then IFS=, read -ra arr <<< "$tags"; for x in "${arr[@]}"; do tj="${tj:+$tj,}\"$x\""; done; fi
          out="${out:+$out,}{\"id\":$id,\"text\":\"$e\",\"tags\":[$tj]}"
        done < <(_store_rows)
        echo "[$out]" ;;
      *) echo "Formato desconocido: $fmt" >&2; exit 2 ;;
    esac ;;
  *) echo "Subcomando desconocido: $cmd" >&2; usage >&2; exit 2 ;;
esac
