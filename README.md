# json-parser

**Stato: completato.** Tutte le sfide di `SFIDE.md` sono fatte (giornaliere, settimanali ed extra).

Progetto per capire come funziona un parser JSON, scritto in C.

## Come funziona un parser JSON

Un parser prende del testo e lo trasforma in una struttura dati che il programma può usare.
Di solito il lavoro si divide in due fasi.

### 1. Lexer (analisi lessicale)

Legge il testo carattere per carattere e lo spezza in **token**, cioè i pezzi minimi che hanno un significato:

- simboli di struttura: `{` `}` `[` `]` `:` `,`
- stringhe tra virgolette
- numeri
- le parole `true`, `false`, `null`

Gli spazi e gli a capo vengono saltati.

Esempio: `{"a": 1}` diventa `{`, `"a"`, `:`, `1`, `}`.

### 2. Parser (analisi sintattica)

Prende la sequenza di token e controlla che rispetti la grammatica del JSON, costruendo man mano l'albero dei valori.
Un valore JSON può essere:

- un oggetto (coppie chiave/valore)
- un array
- una stringa
- un numero
- `true`, `false` o `null`

Oggetti e array possono contenere altri valori, quindi il parser è tipicamente **ricorsivo**: per leggere un oggetto legge una chiave, poi un valore, che a sua volta può essere un oggetto, e così via.

### Errori

Se i token non rispettano la grammatica (una virgola di troppo, una graffa non chiusa, una stringa senza chiusura) il parser deve fermarsi e segnalare l'errore, meglio se con la posizione nel testo.

## Compilare

```
make
./parser
```

Oppure direttamente `make run`. Con `make test` si eseguono tutti i json di `tests/` controllando il codice di uscita.

Senza argomenti usa una stringa di prova. Per leggere un file:

```
./parser tests/annidato.json
```

## Opzioni

Dopo il nome del file si possono mettere:

- `--commenti` accetta i commenti `//` e `/* */`; senza l'opzione il parser resta rigoroso
- `--silenzioso` non stampa i token
- `--estrai PERCORSO` stampa solo quel valore in JSON compatto, come un piccolo `jq`: `./parser tests/annidato.json --estrai 'a.b[2].c'`
- `--valori` parsing in streaming: stampa un valore per riga con il suo percorso (`a.b[2].c = "d"`) senza costruire l'albero
- `--compatto`, `--indentato` o un percorso come `a.b[2].c` per scegliere cosa stampare

## Struttura

- `main.c` sorgente
- `test.json` file di prova
- `tests/` altri json di prova
- `SFIDE.md` esercizi per andare avanti

## Stato attuale

Il lexer legge il testo, mette i token in un array (tipo, testo, riga e colonna) e poi li stampa.
Riconosce graffe, quadre, due punti, virgola, stringhe intere (con `\"` dentro) e numeri (interi, decimali ed esponenti) e `true`/`false`/`null` come singolo token. Gli spazi bianchi vengono saltati.
Gli errori (file vuoto o con un byte NUL, stringa non terminata o con caratteri di controllo non scritti con un escape, numero o letterale non valido, parentesi non bilanciate) escono con codice 1 e un messaggio.
L'annidamento è limitato a 1024 livelli (`PROFONDITA_MAX`), così `[[[[...` molto lunghi non fanno overflow dello stack.
Dai token il parser ricorsivo costruisce l'albero dei valori (oggetto, array, stringa, numero, bool, null) e lo libera a fine esecuzione. Gli errori di sintassi (virgola di troppo, manca `:`, chiave non stringa, valori dopo la fine) escono con 1.
Con un secondo argomento si cerca un percorso nell'albero: `./parser tests/annidato.json 'a.b[2].c'` stampa il valore trovato, oppure `Percorso ... non trovato` ed esce con 1.
Con `--compatto` o `--indentato` al posto del percorso l'albero viene riscritto in JSON, compatto o con due spazi per livello. `make test` controlla che stampare e rileggere dia lo stesso albero.

`make fuzz` (script `fuzz.sh`) prova il parser con input casuali, byte a caso e json validi con qualche carattere cambiato, compilato con gli address sanitizer: ogni uscita deve essere 0 o 1, mai un crash.

## Limiti noti

- `\u0000` dentro le stringhe viene rifiutato: le stringhe dell'albero sono stringhe C e finirebbero al primo `\0`
- nei percorsi (`a.b[2].c`) una chiave che contiene `.` o `[` non si puo' raggiungere
- le colonne nei messaggi di errore contano i byte, quindi una lettera accentata vale 2

## Prestazioni

`make bench` genera un json di circa 7 MB e confronta questo parser (con `--silenzioso`) con `json.load` di Python.
Misurato qui: 0,15 s e 116 MB di memoria per questo parser, 0,11 s e 50 MB per Python.

Dove si perde tempo (gprof su un file da 75 MB, 16 milioni di token):

- circa il 43% del tempo e' in `aggiungiToken`, cioe' nella crescita dell'array dei token; la memoria e' dominata dallo stesso array, perche' ogni `Token` occupa 24 byte (erano 32: mettere il puntatore prima dei campi `int` ha tolto circa 17 MB su 133 nel file da 7 MB)
- compilare con `-O2` (ora nel `Makefile`) ha tolto circa un quarto del tempo, da 2,06 s a 1,58 s sul file da 75 MB
- il file viene letto una volta sola: i token puntano dentro il buffer e non copiano il testo

Idea per andare ancora piu' veloci: non tenere l'array dei token e far leggere il parser direttamente dal lexer.

## Prossimi passi

Tutte le sfide di `SFIDE.md` sono fatte. Si puo' continuare con le idee sulle prestazioni (vedi sopra) o con nuove funzioni.
