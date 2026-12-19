CC = gcc
CFLAGS = -Wall -O2

build:
	$(CC) $(CFLAGS) -o parser main.c

run: build
	./parser

clean:
	rm -f parser parser.exe

# Esegue il parser su tutti i json di tests/ e controlla il codice di uscita:
# i file con nome da errore devono fallire, gli altri passare e devono
# sopravvivere a "stampa, rileggi, stampa" in compatto e in indentato.
test: build
	@fail=0; \
	for f in tests/*.json; do \
		case $$f in \
			tests/numero_*|tests/letterale_*|tests/carattere_*|tests/stringa_controllo.json|tests/commenti.json|tests/commento_non_chiuso.json|tests/parser_*|tests/profondita_troppa.json|tests/vuoto.json|tests/stringa_non_chiusa.json|tests/escape_sconosciuto.json|tests/escape_unicode_*|tests/bilanciamento_incrociato.json|tests/bilanciamento_non_chiusa.json|tests/bilanciamento_chiusa_in_piu.json) atteso=1;; \
			*) atteso=0;; \
		esac; \
		./parser $$f >/dev/null 2>&1; codice=$$?; \
		if [ $$codice -ne $$atteso ]; then echo "FALLITO: $$f (uscita $$codice, attesa $$atteso)"; fail=1; fi; \
		if [ $$atteso -eq 0 ] && [ $$codice -eq 0 ]; then \
			./parser $$f --compatto | tail -1 > .rt_uno.json; \
			./parser .rt_uno.json --compatto | tail -1 > .rt_due.json; \
			./parser $$f --indentato | sed '1,/^Albero costruito/d' > .rt_indentato.json; \
			./parser .rt_indentato.json --compatto | tail -1 > .rt_tre.json; \
			if ! cmp -s .rt_uno.json .rt_due.json; then echo "FALLITO: $$f (compatto, rileggi, compatto)"; fail=1; fi; \
			if ! cmp -s .rt_uno.json .rt_tre.json; then echo "FALLITO: $$f (indentato, rileggi, compatto)"; fail=1; fi; \
		fi; \
	done; \
	rm -f .rt_uno.json .rt_due.json .rt_indentato.json .rt_tre.json; \
	exit $$fail
	@./parser tests/annidato.json 'a.b[2].c' | grep -q 'Trovato: STRINGA d' || { echo "FALLITO: percorso a.b[2].c"; exit 1; }
	@./parser tests/annidato.json 'a.b[1]' | grep -q 'Trovato: NUMERO 2' || { echo "FALLITO: percorso a.b[1]"; exit 1; }
	@if ./parser tests/annidato.json 'a.x' >/dev/null 2>&1; then echo "FALLITO: a.x doveva non trovare"; exit 1; fi
	@if ./parser tests/annidato.json 'a.b[9]' >/dev/null 2>&1; then echo "FALLITO: a.b[9] doveva non trovare"; exit 1; fi
	@if ./parser tests/annidato.json 'a..b' >/dev/null 2>&1; then echo "FALLITO: a..b doveva essere errato"; exit 1; fi
	@./parser tests/annidato.json --compatto | grep -qxF '{"a":{"b":[1,2,{"c":"d"}]}}' || { echo "FALLITO: --compatto su annidato.json"; exit 1; }
	@./parser tests/spazi.json --compatto | grep -qxF '{"a":1}' || { echo "FALLITO: --compatto su spazi.json"; exit 1; }
	@./parser tests/escape_validi.json --compatto | grep -qxF '["a\nb\tc\\d\"e/f\bg\fh\ri","èèA"]' || { echo "FALLITO: --compatto su escape_validi.json"; exit 1; }
	@./parser tests/annidato.json --indentato | sed '1,/^Albero costruito/d' | grep -qxF '        "c": "d"' || { echo "FALLITO: --indentato su annidato.json"; exit 1; }
	@./parser tests/commenti.json --commenti --compatto | grep -qxF '{"a":1,"b":"// non e un commento","c":[true]}' || { echo "FALLITO: --commenti su commenti.json"; exit 1; }
	@if ./parser tests/commento_non_chiuso.json --commenti >/dev/null 2>&1; then echo "FALLITO: commento non chiuso accettato"; exit 1; fi
	@./parser tests/annidato.json --estrai 'a.b[2].c' | grep -qxF '"d"' || { echo "FALLITO: --estrai a.b[2].c"; exit 1; }
	@./parser tests/annidato.json --estrai 'a.b' | grep -qxF '[1,2,{"c":"d"}]' || { echo "FALLITO: --estrai a.b"; exit 1; }
	@if ./parser tests/annidato.json --estrai 'a.zzz' >/dev/null 2>&1; then echo "FALLITO: --estrai su percorso assente"; exit 1; fi
	@./parser tests/annidato.json --valori | grep -cxF -e 'a.b[0] = 1' -e 'a.b[1] = 2' -e 'a.b[2].c = "d"' | grep -qx 3 || { echo "FALLITO: --valori su annidato.json"; exit 1; }
	@./parser tests/letterali.json --valori | grep -qxF '[2] = null' || { echo "FALLITO: --valori su letterali.json"; exit 1; }
	@for f in tests/parser_*.json; do if ./parser $$f --valori >/dev/null 2>&1; then echo "FALLITO: --valori accetta $$f"; exit 1; fi; done
	@test "$$(./parser tests/escape_surrogate.json --silenzioso --compatto | od -An -tx1 | tr -d ' \n')" = "5b22f09f9880222c22efbfbd78222c22c3a8225d0a" || { echo "FALLITO: coppie surrogate in escape_surrogate.json"; exit 1; }
	@if ./parser tests/annidato.json --estrai >/dev/null 2>&1; then echo "FALLITO: --estrai senza percorso accettato"; exit 1; fi
	@if ./parser tests/annidato.json --compato >/dev/null 2>&1; then echo "FALLITO: opzione sconosciuta accettata"; exit 1; fi
	@echo "Tutti i test passati"

# Confronto dei tempi su un json di circa 7 MB (generato al volo) tra questo parser
# e il modulo json di Python. Il file generato viene cancellato alla fine.
bench: build
	@LC_ALL=C awk 'BEGIN{printf "["; for(i=0;i<100000;i++){ if(i) printf ","; printf "{\"id\":%d,\"nome\":\"voce %d\",\"x\":%.3f,\"ok\":true,\"n\":null}", i, i, i*0.5 } print "]"}' > bench.json
	@ls -l bench.json | awk '{print "File: " $$5 " byte"}'
	@echo "--- questo parser"; /usr/bin/time -f "%es  %MKB di memoria" ./parser bench.json --silenzioso
	@echo "--- python json.load"; /usr/bin/time -f "%es  %MKB di memoria" python3 -c "import json; json.load(open('bench.json'))"
	@rm -f bench.json

# Input casuali per cercare crash (vedi fuzz.sh)
fuzz:
	@./fuzz.sh 300
