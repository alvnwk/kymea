# Kyméa

Application de téléphone : envoyer une bouteille à la mer. Version de test.

- Application web installable (écran d'accueil, plein écran, hors connexion).
- Comptes (e-mail, pseudo), amis et mots envoyés à un ami : gardés sur un serveur Supabase. Les mots trouvés sur la plage sont des exemples ; le journal reste sur le téléphone.
- Carte de la côte au phare : calculée sur le téléphone avec les côtes de Natural Earth (domaine public, `cotes.json`).
- Météo réelle par Open-Meteo, seulement après accord pour la position. La hauteur des vagues (Open-Meteo, point au large arrondi à environ 10 km) règle la durée des traversées : de quelques heures à six jours.
- Oiseau messager : un mot porté à un ami en une dizaine de minutes, puis 3 à 5 h de repos (serveur : `supabase/oiseau.sql`).
