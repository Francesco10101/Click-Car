# Attivazione backend Click-Car

Il sito è stato predisposto per usare Supabase per gli account. Il collegamento non è attivo finché non vengono inseriti i dati del progetto.

## 1. Crea il progetto gratuito
1. Apri https://supabase.com/ e crea un account.
2. Crea un progetto chiamato Click-Car. Conserva la password del database in un posto sicuro.
3. Nel pannello del progetto apri SQL Editor e incolla tutto il contenuto di `backend-supabase.sql`, poi premi Run.

## 2. Collega il sito
1. In Supabase apri Project Settings > API.
2. Copia Project URL e la chiave anon/public (NON la service_role).
3. Apri `supabase-config.js` nel repository Click-Car e sostituisci i due valori segnaposto.
4. Salva il file. GitHub Pages pubblicherà l'aggiornamento.

## 3. Sicurezza e limiti attuali
- Login e registrazione usano Supabase Auth; abilita la conferma email in Authentication > Providers > Email.
- La chiave anon/public è destinata al browser; non pubblicare mai service_role, password del database o credenziali private.
- Il database crea profili, aste e offerte con Row Level Security. Le offerte vengono validate sul database, con rilancio minimo di 100 euro.
- Il catalogo attuale resta dimostrativo finché non viene caricato un inventario reale e il back-office non viene completato.
- Le aste non vanno aperte al pubblico prima di aver definito regolamento, verifiche degli utenti, gestione pagamenti, privacy e requisiti legali.
- Per nominare il primo amministratore, dopo aver creato il tuo account, esegui nel SQL Editor una query mirata sul tuo indirizzo email, impostando il ruolo admin solo per l'account proprietario.
