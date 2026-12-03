# Laser Show Rent Agenda: online zetten

Je hebt twee gratis accounts nodig: **Supabase** (de database en de inlog) en **Netlify** (de website zelf). Reken op ongeveer 20 minuten.

## Stap 1: Supabase-project maken
1. Ga naar supabase.com, kies "Start your project" en maak een account.
2. Klik "New project". Naam: `lsr-agenda`. Kies een wachtwoord voor de database (bewaar het) en als regio bijvoorbeeld "West EU (Frankfurt)". Wacht tot het project klaar is.

## Stap 2: Database instellen
1. Klik links op **SQL Editor** en dan "New query".
2. Open het bestand `setup.sql`, kopieer alles, plak het in Supabase en klik **Run**. Je ziet "Success".
3. Wil je je huidige klussen en personeel meenemen? Doe hetzelfde met `import.sql` (daarna, niet ervoor).

## Stap 3: Je gegevens in config.js zetten
1. In Supabase: **Project Settings** (tandwiel) → **API** (of "API Keys").
2. Kopieer de **Project URL** (begint met https://) en de **anon public** key (de lange sleutel; in de nieuwe versie heet die "publishable key").
3. Open `config.js` in Kladblok en vervang `PLAK-HIER-JE-PROJECT-URL` en `PLAK-HIER-JE-ANON-PUBLIC-KEY`. Laat de aanhalingstekens staan. Sla op.
(Deze sleutel mag openbaar zijn. De echte beveiliging zit in de database-regels uit stap 2.)

## Stap 4: De site online zetten
1. Ga naar app.netlify.com/drop en maak een gratis account.
2. Sleep de **hele map** met alle bestanden (index.html, thanks.html, config.js, enz.) op de pagina. Na een paar seconden heb je een adres als `https://iets-willekeurigs.netlify.app`.
3. Eventueel: kies bij Site settings een mooiere naam, bijvoorbeeld `lsr-agenda.netlify.app`.

## Stap 5: Supabase vertellen waar de site staat
1. In Supabase: **Authentication** → **URL Configuration**.
2. Zet bij **Site URL** het adres van je Netlify-site. Voeg hetzelfde adres ook toe bij **Redirect URLs** (met `/**` erachter) en klik Save.
3. **Authentication** → **Sign In / Providers** → **Email**: zet "Confirm email" uit als je wilt dat crew direct kan inloggen zonder bevestigingsmail.

## Stap 6: Jij eerst
Open de site en maak **als eerste** een account met jouw e-mail. Het eerste account wordt automatisch **beheerder**. Geef de link pas daarna aan anderen. Daarna kun je je collega laten registreren en op het tabblad Staff, onder Accounts, op "Maak beheerder" klikken.

## Crew uitnodigen
1. De crew opent de link en kiest "Account maken" met e-mail en wachtwoord.
2. Ze zien dan: "Account aangemaakt, de eigenaar moet je nog koppelen".
3. Jij gaat naar Staff, opent de persoon en kiest bij **Account** hun e-mailadres. Opslaan.
4. Vanaf dat moment zien ze alleen hun eigen klussen en kunnen ze hun beschikbaarheid invullen. Jij ziet dat bij het plannen.

## Accept/decline in de mail
De knoppen in de uitnodiging gaan naar `thanks.html` op jouw site. De crew ziet "Bedankt voor uw antwoord" en bij jou verschijnt automatisch "accepted" of "declined". Je hebt geen ntfy meer nodig.

## Later aanpassingen laten doen
Vraag het mij in de chat. Ik pas de bestanden aan en jij sleept de map opnieuw naar Netlify (Deploys → sleep de map op de pagina). Als er iets aan de database verandert, geef ik je een stukje SQL om in Supabase te plakken.

## Als iets niet werkt
- Wit scherm of "niet gekoppeld": klopt `config.js` (beide gegevens, met aanhalingstekens)?
- Inloggen lukt maar je ziet niets: je account is geen beheerder. Alleen het eerste account is dat.
- Stuur me een schermafbeelding en wat je deed.
