#!/usr/bin/env bash
# Junta os repositórios-base do Prospector AI em um único repositório,
# cada um em sua própria pasta.
#
# Uso:
#   ./merge_prospector_repos.sh                                   # só monta localmente
#   ./merge_prospector_repos.sh git@github.com:voce/vazio.git     # monta e faz push
#
# Variáveis opcionais:
#   SQUASH=0   mantém o histórico completo de commits (padrão: 1 = um commit por repo,
#              muito mais rápido e leve; n8n, crawlee e vercel/ai têm históricos enormes)
#   WORKDIR=x  nome da pasta local (padrão: prospector-ai)

set -uo pipefail

# Formato: "URL|pasta-de-destino"
REPOS=(
  "https://github.com/its-tahir/presence-zero.git|presence-zero"
  "https://github.com/RippleCheck/Ripple-Lead-Finder.git|Ripple-Lead-Finder"
  "https://github.com/frankdotdev/Leadfinder.git|Leadfinder"
  "https://github.com/gosom/google-maps-scraper.git|google-maps-scraper"
  "https://github.com/D4Vinci/Scrapling.git|Scrapling"
  "https://github.com/apify/crawlee.git|crawlee"
  "https://github.com/buildingopen/openpage.git|openpage"
  "https://github.com/n8n-io/n8n.git|n8n"
  "https://github.com/vercel/ai.git|vercel-ai"
)

DEST_URL="${1:-}"
WORKDIR="${WORKDIR:-prospector-ai}"
SQUASH="${SQUASH:-1}"

if [[ -e "$WORKDIR" ]]; then
  echo "Erro: a pasta '$WORKDIR' já existe. Remova-a ou defina outro WORKDIR." >&2
  exit 1
fi

mkdir "$WORKDIR"
cd "$WORKDIR" || exit 1
git init -q -b main
git commit -q --allow-empty -m "chore: commit inicial"   # o subtree exige um commit prévio

OK=()
FAILED=()

for entry in "${REPOS[@]}"; do
  url="${entry%%|*}"
  if [[ "$entry" == *"|"* ]]; then name="${entry#*|}"; else name="$(basename "$url" .git)"; fi

  if [[ -e "$name" ]]; then
    echo "✘ $name: pasta já existe, pulando" >&2
    FAILED+=("$name (pasta duplicada)")
    continue
  fi

  # Descobre a branch padrão (main, master, etc.)
  if ! branch="$(git ls-remote --symref "$url" HEAD 2>/dev/null | awk '/^ref:/ {sub("refs/heads/", "", $2); print $2}')" || [[ -z "$branch" ]]; then
    echo "✘ $name: não consegui acessar $url (URL errada, repo privado ou sem internet)" >&2
    FAILED+=("$name (inacessível)")
    continue
  fi

  echo "→ Importando $name (branch: $branch, squash: $SQUASH)"
  args=(--prefix="$name" "$url" "$branch" -m "feat: importa $name")
  [[ "$SQUASH" == "1" ]] && args+=(--squash)

  if git subtree add "${args[@]}"; then
    OK+=("$name")
  else
    echo "✘ $name: falha ao importar" >&2
    git merge --abort 2>/dev/null || true
    FAILED+=("$name (erro no import)")
  fi
done

echo
echo "Importados (${#OK[@]}): ${OK[*]:-nenhum}"
if (( ${#FAILED[@]} )); then
  echo "Com problema (${#FAILED[@]}): ${FAILED[*]}"
fi

if (( ${#OK[@]} == 0 )); then
  echo "Nada foi importado; não vou fazer push." >&2
  exit 1
fi

if [[ -n "$DEST_URL" ]]; then
  git remote add origin "$DEST_URL"
  git push -u origin main && echo "✔ Enviado para $DEST_URL"
else
  echo "✔ Pronto em ./$WORKDIR (sem push). Para enviar:"
  echo "  cd $WORKDIR && git remote add origin <URL> && git push -u origin main"
fi
