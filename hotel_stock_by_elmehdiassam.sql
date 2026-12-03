--
-- PostgreSQL database dump
--


-- Dumped from database version 18.7
-- Dumped by pg_dump version 18.7

SET statement_timeout = 0;
SET lock_timeout = 0;
SET idle_in_transaction_session_timeout = 0;
SET client_encoding = 'UTF8';
SET standard_conforming_strings = on;
SELECT pg_catalog.set_config('search_path', '', false);
SET check_function_bodies = false;
SET xmloption = content;
SET client_min_messages = warning;
SET row_security = off;

SET default_tablespace = '';

SET default_table_access_method = heap;

--
-- Name: items; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.items (
    item_id integer NOT NULL,
    item_code character varying(20) NOT NULL,
    item_name character varying(150) NOT NULL,
    category character varying(60) NOT NULL,
    unit character varying(30) NOT NULL,
    supplier_id integer,
    initial_stock numeric(12,2) DEFAULT 0 NOT NULL,
    initial_unit_cost_mad numeric(12,2) DEFAULT 0 NOT NULL,
    min_stock numeric(12,2) DEFAULT 0 NOT NULL,
    expiry_date date,
    created_at timestamp without time zone DEFAULT CURRENT_TIMESTAMP
);


--
-- Name: items_item_id_seq; Type: SEQUENCE; Schema: public; Owner: -
--

CREATE SEQUENCE public.items_item_id_seq
    AS integer
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1;


--
-- Name: items_item_id_seq; Type: SEQUENCE OWNED BY; Schema: public; Owner: -
--

ALTER SEQUENCE public.items_item_id_seq OWNED BY public.items.item_id;


--
-- Name: stock_movements; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.stock_movements (
    movement_id integer NOT NULL,
    item_id integer NOT NULL,
    movement_type character varying(10) NOT NULL,
    quantity numeric(12,2) NOT NULL,
    unit_cost_mad numeric(12,2),
    movement_date date DEFAULT CURRENT_DATE NOT NULL,
    notes character varying(255),
    created_at timestamp without time zone DEFAULT CURRENT_TIMESTAMP,
    CONSTRAINT stock_movements_movement_type_check CHECK (((movement_type)::text = ANY ((ARRAY['IN'::character varying, 'OUT'::character varying])::text[]))),
    CONSTRAINT stock_movements_quantity_check CHECK ((quantity > (0)::numeric))
);


--
-- Name: stock_movements_movement_id_seq; Type: SEQUENCE; Schema: public; Owner: -
--

CREATE SEQUENCE public.stock_movements_movement_id_seq
    AS integer
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1;


--
-- Name: stock_movements_movement_id_seq; Type: SEQUENCE OWNED BY; Schema: public; Owner: -
--

ALTER SEQUENCE public.stock_movements_movement_id_seq OWNED BY public.stock_movements.movement_id;


--
-- Name: suppliers; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.suppliers (
    supplier_id integer NOT NULL,
    supplier_name character varying(120) NOT NULL,
    contact_info character varying(150),
    created_at timestamp without time zone DEFAULT CURRENT_TIMESTAMP
);


--
-- Name: suppliers_supplier_id_seq; Type: SEQUENCE; Schema: public; Owner: -
--

CREATE SEQUENCE public.suppliers_supplier_id_seq
    AS integer
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1;


--
-- Name: suppliers_supplier_id_seq; Type: SEQUENCE OWNED BY; Schema: public; Owner: -
--

ALTER SEQUENCE public.suppliers_supplier_id_seq OWNED BY public.suppliers.supplier_id;


--
-- Name: v_stock_valuation; Type: VIEW; Schema: public; Owner: -
--

CREATE VIEW public.v_stock_valuation AS
 WITH mvt_summary AS (
         SELECT stock_movements.item_id,
            COALESCE(sum(
                CASE
                    WHEN ((stock_movements.movement_type)::text = 'IN'::text) THEN stock_movements.quantity
                    ELSE (0)::numeric
                END), (0)::numeric) AS total_in_qty,
            COALESCE(sum(
                CASE
                    WHEN ((stock_movements.movement_type)::text = 'IN'::text) THEN (stock_movements.quantity * stock_movements.unit_cost_mad)
                    ELSE (0)::numeric
                END), (0)::numeric) AS total_in_value,
            COALESCE(sum(
                CASE
                    WHEN ((stock_movements.movement_type)::text = 'OUT'::text) THEN stock_movements.quantity
                    ELSE (0)::numeric
                END), (0)::numeric) AS total_out_qty
           FROM public.stock_movements
          GROUP BY stock_movements.item_id
        ), base_calc AS (
         SELECT i.item_id,
            i.item_code,
            i.item_name,
            i.category,
            i.unit,
            s.supplier_name,
            i.initial_stock,
            COALESCE(m.total_in_qty, (0)::numeric) AS total_in,
            COALESCE(m.total_out_qty, (0)::numeric) AS total_out,
            ((i.initial_stock + COALESCE(m.total_in_qty, (0)::numeric)) - COALESCE(m.total_out_qty, (0)::numeric)) AS current_stock,
            i.min_stock,
            round((((i.initial_stock * i.initial_unit_cost_mad) + COALESCE(m.total_in_value, (0)::numeric)) / NULLIF((i.initial_stock + COALESCE(m.total_in_qty, (0)::numeric)), (0)::numeric)), 2) AS cmup_mad,
            i.expiry_date
           FROM ((public.items i
             LEFT JOIN public.suppliers s ON ((i.supplier_id = s.supplier_id)))
             LEFT JOIN mvt_summary m ON ((i.item_id = m.item_id)))
        )
 SELECT item_id,
    item_code,
    item_name,
    category,
    unit,
    supplier_name,
    initial_stock,
    total_in,
    total_out,
    current_stock,
    min_stock,
    cmup_mad,
    round((current_stock * cmup_mad), 2) AS stock_value_mad,
    round((total_out * cmup_mad), 2) AS consumed_value_mad,
        CASE
            WHEN (current_stock <= (0)::numeric) THEN 'RUPTURE'::text
            WHEN (current_stock <= min_stock) THEN 'ALERTE STOCK'::text
            ELSE 'OK'::text
        END AS stock_status,
    expiry_date
   FROM base_calc;


--
-- Name: v_abc_analysis; Type: VIEW; Schema: public; Owner: -
--

CREATE VIEW public.v_abc_analysis AS
 WITH base AS (
         SELECT v_stock_valuation.item_code,
            v_stock_valuation.item_name,
            v_stock_valuation.category,
            v_stock_valuation.current_stock,
            v_stock_valuation.cmup_mad,
            v_stock_valuation.stock_value_mad,
            v_stock_valuation.consumed_value_mad,
            v_stock_valuation.stock_status,
            sum(v_stock_valuation.consumed_value_mad) OVER () AS total_consumed_value,
            sum(v_stock_valuation.consumed_value_mad) OVER (ORDER BY v_stock_valuation.consumed_value_mad DESC, v_stock_valuation.item_code) AS cumulative_consumed_value
           FROM public.v_stock_valuation
        )
 SELECT item_code,
    item_name,
    category,
    current_stock,
    cmup_mad,
    stock_value_mad,
    consumed_value_mad,
    round(((consumed_value_mad / NULLIF(total_consumed_value, (0)::numeric)) * (100)::numeric), 2) AS pct_consumed,
    round(((cumulative_consumed_value / NULLIF(total_consumed_value, (0)::numeric)) * (100)::numeric), 2) AS cumulative_pct,
        CASE
            WHEN (((cumulative_consumed_value - consumed_value_mad) / NULLIF(total_consumed_value, (0)::numeric)) <= 0.80) THEN 'A'::text
            WHEN (((cumulative_consumed_value - consumed_value_mad) / NULLIF(total_consumed_value, (0)::numeric)) <= 0.95) THEN 'B'::text
            ELSE 'C'::text
        END AS abc_class,
    stock_status
   FROM base
  ORDER BY consumed_value_mad DESC, item_code;


--
-- Name: items item_id; Type: DEFAULT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.items ALTER COLUMN item_id SET DEFAULT nextval('public.items_item_id_seq'::regclass);


--
-- Name: stock_movements movement_id; Type: DEFAULT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.stock_movements ALTER COLUMN movement_id SET DEFAULT nextval('public.stock_movements_movement_id_seq'::regclass);


--
-- Name: suppliers supplier_id; Type: DEFAULT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.suppliers ALTER COLUMN supplier_id SET DEFAULT nextval('public.suppliers_supplier_id_seq'::regclass);


--
-- Data for Name: items; Type: TABLE DATA; Schema: public; Owner: -
--

INSERT INTO public.items VALUES (1, 'FB02', 'Cafe en grains 1kg', 'F&B / Economat', 'Paquet', 1, 18.00, 140.00, 8.00, '2027-02-10', '2026-11-30 03:00:47.081841');
INSERT INTO public.items VALUES (2, 'FB01', 'Huile de table 5L', 'F&B / Economat', 'Bidon', 1, 25.00, 85.00, 10.00, '2027-05-15', '2026-11-30 03:00:47.081841');
INSERT INTO public.items VALUES (3, 'HK01', 'Gel douche flacon 500ml', 'Housekeeping / Accueil', 'Flacon', 3, 120.00, 18.00, 40.00, '2027-08-30', '2026-11-30 03:00:47.081841');
INSERT INTO public.items VALUES (4, 'FB03', 'Lait UHT 1L', 'F&B / Economat', 'Litre', 2, 60.00, 10.50, 24.00, '2026-12-08', '2026-11-30 03:00:47.081841');
INSERT INTO public.items VALUES (5, 'EN01', 'Detergent multi-usages 5L', 'Entretien / Menage', 'Bidon', 4, 30.00, 55.00, 10.00, '2027-06-20', '2026-11-30 03:00:47.081841');
INSERT INTO public.items VALUES (6, 'FB04', 'Jus d''orange 1L', 'F&B / Economat', 'Brique', 2, 40.00, 12.00, 15.00, '2026-11-25', '2026-11-30 03:00:47.081841');
INSERT INTO public.items VALUES (7, 'HK02', 'Drap plat 2 personnes', 'Linge', 'Piece', 3, 90.00, 110.00, 30.00, NULL, '2026-11-30 03:00:47.081841');
INSERT INTO public.items VALUES (8, 'HK03', 'Serviette de bain 70x140', 'Linge', 'Piece', 3, 150.00, 65.00, 50.00, NULL, '2026-11-30 03:00:47.081841');
INSERT INTO public.items VALUES (9, 'EN02', 'Papier toilette rouleau', 'Entretien / Menage', 'Rouleau', 4, 240.00, 4.50, 80.00, NULL, '2026-11-30 03:00:47.081841');
INSERT INTO public.items VALUES (10, 'EN03', 'Sac poubelle 100L', 'Entretien / Menage', 'Rouleau', 4, 50.00, 22.00, 20.00, NULL, '2026-11-30 03:00:47.081841');
INSERT INTO public.items VALUES (11, 'HK04', 'Shampoing hotel 30ml', 'Housekeeping / Accueil', 'Flacon', 3, 300.00, 3.50, 100.00, '2027-04-15', '2026-11-30 03:00:47.081841');
INSERT INTO public.items VALUES (12, 'FB05', 'Sucre en morceaux 1kg', 'F&B / Economat', 'Paquet', 1, 45.00, 11.00, 15.00, '2027-08-15', '2026-11-30 03:00:47.081841');
INSERT INTO public.items VALUES (13, 'FB06', 'Farine patissiere 25kg', 'F&B / Economat', 'Sac', 1, 12.00, 135.00, 4.00, '2027-04-10', '2026-11-30 03:00:47.081841');
INSERT INTO public.items VALUES (14, 'FB07', 'Eau minerale 1.5L (Pack 6)', 'F&B / Economat', 'Pack', 2, 80.00, 21.00, 30.00, '2027-06-30', '2026-11-30 03:00:47.081841');
INSERT INTO public.items VALUES (15, 'HK05', 'Savon individuel 20g', 'Housekeeping / Accueil', 'Piece', 3, 400.00, 2.50, 150.00, '2027-05-10', '2026-11-30 03:00:47.081841');
INSERT INTO public.items VALUES (16, 'HK06', 'Taie d''oreiller coton', 'Linge', 'Piece', 3, 120.00, 35.00, 40.00, NULL, '2026-11-30 03:00:47.081841');
INSERT INTO public.items VALUES (17, 'EN04', 'Eau de Javel 5L', 'Entretien / Menage', 'Bidon', 4, 25.00, 28.00, 10.00, '2027-04-25', '2026-11-30 03:00:47.081841');
INSERT INTO public.items VALUES (18, 'EN05', 'Desinfectant sol 5L', 'Entretien / Menage', 'Bidon', 4, 20.00, 45.00, 8.00, '2027-07-15', '2026-11-30 03:00:47.081841');


--
-- Data for Name: stock_movements; Type: TABLE DATA; Schema: public; Owner: -
--

INSERT INTO public.stock_movements VALUES (1, 2, 'IN', 15.00, 85.00, '2026-11-02', 'BL-101 - Fournisseur A', '2026-11-30 03:00:47.081841');
INSERT INTO public.stock_movements VALUES (2, 4, 'IN', 30.00, 10.50, '2026-11-05', 'BL-102 - Fournisseur B', '2026-11-30 03:00:47.081841');
INSERT INTO public.stock_movements VALUES (3, 3, 'IN', 50.00, 18.00, '2026-11-08', 'BL-103 - Fournisseur C', '2026-11-30 03:00:47.081841');
INSERT INTO public.stock_movements VALUES (4, 1, 'IN', 12.00, 140.00, '2026-11-10', 'BL-104 - Fournisseur A', '2026-11-30 03:00:47.081841');
INSERT INTO public.stock_movements VALUES (5, 5, 'IN', 15.00, 55.00, '2026-11-14', 'BL-105 - Fournisseur D', '2026-11-30 03:00:47.081841');
INSERT INTO public.stock_movements VALUES (6, 1, 'IN', 10.00, 145.00, '2026-11-29', 'BL-106 - Fournisseur A', '2026-11-30 03:00:47.081841');
INSERT INTO public.stock_movements VALUES (7, 12, 'IN', 30.00, 11.50, '2026-11-05', 'BL-107 - Fournisseur A', '2026-11-30 03:00:47.081841');
INSERT INTO public.stock_movements VALUES (8, 13, 'IN', 10.00, 135.00, '2026-11-08', 'BL-108 - Fournisseur A', '2026-11-30 03:00:47.081841');
INSERT INTO public.stock_movements VALUES (9, 14, 'IN', 60.00, 21.00, '2026-11-10', 'BL-109 - Fournisseur B', '2026-11-30 03:00:47.081841');
INSERT INTO public.stock_movements VALUES (10, 15, 'IN', 200.00, 2.50, '2026-11-12', 'BL-110 - Fournisseur C', '2026-11-30 03:00:47.081841');
INSERT INTO public.stock_movements VALUES (11, 17, 'IN', 20.00, 28.00, '2026-11-15', 'BL-111 - Fournisseur D', '2026-11-30 03:00:47.081841');
INSERT INTO public.stock_movements VALUES (12, 2, 'OUT', 12.00, NULL, '2026-11-03', 'Cuisine / Restauration', '2026-11-30 03:00:47.081841');
INSERT INTO public.stock_movements VALUES (13, 4, 'OUT', 55.00, NULL, '2026-11-06', 'Cuisine / Petit-dejeuner', '2026-11-30 03:00:47.081841');
INSERT INTO public.stock_movements VALUES (14, 3, 'OUT', 40.00, NULL, '2026-11-09', 'Housekeeping / Chambres', '2026-11-30 03:00:47.081841');
INSERT INTO public.stock_movements VALUES (15, 1, 'OUT', 10.00, NULL, '2026-11-12', 'Cuisine / Petit-dejeuner', '2026-11-30 03:00:47.081841');
INSERT INTO public.stock_movements VALUES (16, 5, 'OUT', 10.00, NULL, '2026-11-15', 'Entretien / Menage', '2026-11-30 03:00:47.081841');
INSERT INTO public.stock_movements VALUES (17, 1, 'OUT', 18.00, NULL, '2026-11-29', 'Cuisine / Petit-dejeuner', '2026-11-30 03:00:47.081841');
INSERT INTO public.stock_movements VALUES (18, 2, 'OUT', 20.00, NULL, '2026-11-29', 'Cuisine / Restauration', '2026-11-30 03:00:47.081841');
INSERT INTO public.stock_movements VALUES (19, 12, 'OUT', 40.00, NULL, '2026-11-10', 'Cuisine / Petit-dejeuner', '2026-11-30 03:00:47.081841');
INSERT INTO public.stock_movements VALUES (20, 13, 'OUT', 16.00, NULL, '2026-11-14', 'Cuisine / Patisserie', '2026-11-30 03:00:47.081841');
INSERT INTO public.stock_movements VALUES (21, 14, 'OUT', 95.00, NULL, '2026-11-18', 'Restauration / Bar', '2026-11-30 03:00:47.081841');
INSERT INTO public.stock_movements VALUES (22, 15, 'OUT', 350.00, NULL, '2026-11-20', 'Housekeeping / Chambres', '2026-11-30 03:00:47.081841');
INSERT INTO public.stock_movements VALUES (23, 17, 'OUT', 30.00, NULL, '2026-11-22', 'Entretien / Menage', '2026-11-30 03:00:47.081841');
INSERT INTO public.stock_movements VALUES (24, 9, 'OUT', 140.00, NULL, '2026-11-25', 'Housekeeping / Chambres', '2026-11-30 03:00:47.081841');


--
-- Data for Name: suppliers; Type: TABLE DATA; Schema: public; Owner: -
--

INSERT INTO public.suppliers VALUES (1, 'Fournisseur A', 'F&B / Economat', '2026-11-30 03:00:47.081841');
INSERT INTO public.suppliers VALUES (2, 'Fournisseur B', 'Boissons & Produits Laitiers', '2026-11-30 03:00:47.081841');
INSERT INTO public.suppliers VALUES (3, 'Fournisseur C', 'Housekeeping / Accueil', '2026-11-30 03:00:47.081841');
INSERT INTO public.suppliers VALUES (4, 'Fournisseur D', 'Entretien / Menage', '2026-11-30 03:00:47.081841');


--
-- Name: items_item_id_seq; Type: SEQUENCE SET; Schema: public; Owner: -
--

SELECT pg_catalog.setval('public.items_item_id_seq', 18, true);


--
-- Name: stock_movements_movement_id_seq; Type: SEQUENCE SET; Schema: public; Owner: -
--

SELECT pg_catalog.setval('public.stock_movements_movement_id_seq', 24, true);


--
-- Name: suppliers_supplier_id_seq; Type: SEQUENCE SET; Schema: public; Owner: -
--

SELECT pg_catalog.setval('public.suppliers_supplier_id_seq', 4, true);


--
-- Name: items items_item_code_key; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.items
    ADD CONSTRAINT items_item_code_key UNIQUE (item_code);


--
-- Name: items items_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.items
    ADD CONSTRAINT items_pkey PRIMARY KEY (item_id);


--
-- Name: stock_movements stock_movements_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.stock_movements
    ADD CONSTRAINT stock_movements_pkey PRIMARY KEY (movement_id);


--
-- Name: suppliers suppliers_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.suppliers
    ADD CONSTRAINT suppliers_pkey PRIMARY KEY (supplier_id);


--
-- Name: suppliers suppliers_supplier_name_key; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.suppliers
    ADD CONSTRAINT suppliers_supplier_name_key UNIQUE (supplier_name);


--
-- Name: items items_supplier_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.items
    ADD CONSTRAINT items_supplier_id_fkey FOREIGN KEY (supplier_id) REFERENCES public.suppliers(supplier_id);


--
-- Name: stock_movements stock_movements_item_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.stock_movements
    ADD CONSTRAINT stock_movements_item_id_fkey FOREIGN KEY (item_id) REFERENCES public.items(item_id) ON DELETE CASCADE;


--
-- PostgreSQL database dump complete
--


