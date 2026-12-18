#!/bin/bash
# Prova il parser con input casuali e cerca crash (segnali, errori di memoria).
# Usa il parser compilato con gli address sanitizer: un esito 0 o 1 va bene,
# qualunque altra cosa o un messaggio dei sanitizer e' un problema.
# Uso: ./fuzz.sh [numero_di_prove]   (default 300)
prove=${1:-300}
bin=.rt_parser_asan
gcc -Wall -g -fsanitize=address,undefined -o $bin main.c || exit 1

validi=$(ls tests/*.json | grep -v -E 'numero_|letterale_|carattere_|parser_|vuoto|non_chiusa|sconosciuto|unicode_|bilanciamento_(incrociato|non_chiusa|chiusa_in_piu)|profondita_troppa')
problemi=0

for n in $(seq 1 $prove); do
    # meta' delle prove: byte completamente casuali; l'altra meta': un json valido
    # con qualche carattere sostituito, cosi' si arriva piu in profondita'
    if [ $((n % 2)) -eq 0 ]; then
        head -c $((RANDOM % 200 + 1)) /dev/urandom | tr -d '\000' > .rt_fuzz.json
    else
        file=$(echo "$validi" | shuf -n 1)
        LC_ALL=C awk -v seme=$n 'BEGIN { srand(seme); RS="^$" }
            { t = $0; k = int(rand() * 4) + 1
              for (j = 0; j < k; j++) {
                  p = int(rand() * length(t)) + 1
                  c = substr("{}[]\",:\\ 0aez-.", int(rand() * 16) + 1, 1)
                  t = substr(t, 1, p - 1) c substr(t, p + 1)
              }
              printf "%s", t }' "$file" > .rt_fuzz.json
    fi
    ./$bin .rt_fuzz.json --silenzioso > /dev/null 2> .rt_fuzz_err.txt
    codice=$?
    if [ $codice -gt 1 ] || grep -q -E 'Sanitizer|runtime error' .rt_fuzz_err.txt; then
        cp .rt_fuzz.json fuzz_crash_$n.json
        echo "PROBLEMA alla prova $n (uscita $codice): input salvato in fuzz_crash_$n.json"
        problemi=$((problemi + 1))
    fi
done

rm -f .rt_fuzz.json .rt_fuzz_err.txt $bin
if [ $problemi -eq 0 ]; then
    echo "Nessun crash in $prove prove"
fi
exit $problemi
