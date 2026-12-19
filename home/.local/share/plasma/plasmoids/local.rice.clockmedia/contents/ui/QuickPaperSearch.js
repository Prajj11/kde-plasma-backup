// Search routines from quickPaper, shell.qml at 394b83669aefc4dda61085ba4b1c41725d0677e1.
// Copyright (c) 2026 CheikhNaro. MIT license: LICENSE.quickPaper.
.pragma library

function normaliser(s) {
    return s.toLowerCase().normalize("NFD").replace(/[\u0300-\u036f]/g, "")
}
// Score « fzf-like » : on essaie chaque occurrence du 1er caractère et on
// garde la meilleure (le match glouton ratait « dark red forest » pour « red »).
// Bonus début de mot / séquence contiguë / départ tôt ; pénalité trou + longueur.
function scoreFlou(terme, texte) {
    let meilleur = -1
    for (let s = 0; s < texte.length; ++s) {
        if (texte[s] !== terme[0]) continue
        let ti = s, score = 0, suite = 0, dernier = -2, ok = true
        for (let i = 0; i < terme.length; ++i) {
            let trouve = -1
            while (ti < texte.length) {
                if (texte[ti] === terme[i]) { trouve = ti; ++ti; break }
                ++ti
            }
            if (trouve < 0) { ok = false; break }
            const debutMot = trouve === 0 || /[\s_\-./]/.test(texte[trouve - 1])
            suite = trouve === dernier + 1 ? suite + 1 : 0
            score += 16
            if (debutMot) score += 14
            score += suite * 10
            if (i === 0) score += Math.max(0, 12 - trouve)
            if (dernier >= 0 && trouve > dernier + 1) score -= (trouve - dernier - 1) * 2
            dernier = trouve
        }
        if (ok && score > meilleur) meilleur = score
    }
    return meilleur < 0 ? -1 : meilleur - texte.length * 0.05
}

// Adapt the upstream ranking to the Plasma service's entry objects.
function filterEntries(entries, query) {
    const terms = normaliser(query).split(/\s+/).filter(term => term)
    if (!terms.length)
        return entries
    const scores = []
    for (const entry of entries) {
        const title = normaliser(entry.title)
        let total = 0
        for (const term of terms) {
            const score = scoreFlou(term, title)
            if (score < 0) {
                total = -1
                break
            }
            total += score
        }
        if (total >= 0)
            scores.push({entry, score: total})
    }
    scores.sort((a, b) => b.score - a.score || a.entry.title.length - b.entry.title.length)
    return scores.map(result => result.entry)
}
