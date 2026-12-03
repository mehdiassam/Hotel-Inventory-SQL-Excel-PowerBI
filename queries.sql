-- 1. Articles en alerte de stock
SELECT item_code, item_name, category, current_stock, stock_status FROM v_stock_valuation WHERE stock_status = 'ALERTE STOCK';

-- 2. Valeur du stock et consommation par categorie
SELECT category, COUNT(*) AS nb_articles, SUM(stock_value_mad) AS total_stock_mad, SUM(consumed_value_mad) AS total_consumed_mad FROM v_stock_valuation GROUP BY category ORDER BY total_stock_mad DESC;

-- 3. Consommation par service / departement (en valeur MAD)
SELECT m.notes AS service_departement, COUNT(*) AS nb_sorties, SUM(m.quantity * v.cmup_mad) AS valeur_consommee_mad FROM stock_movements m JOIN v_stock_valuation v ON v.item_id = m.item_id WHERE m.movement_type = 'OUT' GROUP BY m.notes ORDER BY valeur_consommee_mad DESC;

-- 4. Analyse des fournisseurs (GROUP BY + HAVING)
SELECT s.supplier_name, COUNT(m.movement_id) AS nb_livraisons, SUM(m.quantity * m.unit_cost_mad) AS montant_total_achats_mad FROM suppliers s JOIN items i ON i.supplier_id = s.supplier_id JOIN stock_movements m ON m.item_id = i.item_id WHERE m.movement_type = 'IN' GROUP BY s.supplier_name HAVING COUNT(m.movement_id) >= 2 ORDER BY montant_total_achats_mad DESC;

-- 5. Stock dormant hors categorie Linge
SELECT item_code, item_name, category, current_stock, stock_value_mad FROM v_stock_valuation WHERE consumed_value_mad = 0 AND category <> 'Linge' ORDER BY stock_value_mad DESC;
