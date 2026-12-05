-- À COLLER DANS LA CONSOLE NEON (SQL Editor), EN UNE FOIS.
--
-- Efface la fréquence cardiaque et les calories déjà enregistrées sur le serveur.
--
-- Elles viennent d'Apple Santé, et la politique de confidentialité, la fiche App Store et les
-- notes à l'équipe de revue disent que ce qui est lu dans Santé ne quitte jamais l'appareil. Le
-- serveur ne les stocke plus depuis le 5 décembre 2026 (api/activities, handleCreate) ; ce
-- fichier retire celles qui y étaient déjà. Les sorties elles-mêmes ne sont pas touchées :
-- distance, durée, allure, tracé et titre restent.
--
-- Sans retour possible : la valeur reste de toute façon sur le téléphone de la personne, dans
-- Santé et dans l'historique de l'app.

UPDATE activities
   SET avg_heart_rate = NULL, kcal = NULL
 WHERE avg_heart_rate IS NOT NULL OR kcal IS NOT NULL;

-- Doit rendre 0.
SELECT count(*) AS restantes FROM activities WHERE avg_heart_rate IS NOT NULL OR kcal IS NOT NULL;
