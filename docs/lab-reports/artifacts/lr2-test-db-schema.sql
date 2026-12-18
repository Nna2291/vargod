--
-- PostgreSQL database dump
--

\restrict hTzdMP5R0SAbe77mpkJWAVxnr19NDl50vtywShMVe86WVl30VVCdlpvPo0GfGVi

-- Dumped from database version 16.16
-- Dumped by pg_dump version 16.16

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
-- Name: audit_log; Type: TABLE; Schema: public; Owner: vargod_test
--

CREATE TABLE public.audit_log (
    id uuid NOT NULL,
    user_id uuid,
    user_email character varying(255),
    action character varying(50) NOT NULL,
    target_type character varying(50),
    target_id uuid,
    payload text,
    created_at timestamp with time zone NOT NULL
);


ALTER TABLE public.audit_log OWNER TO vargod_test;

--
-- Name: comparison_experiments; Type: TABLE; Schema: public; Owner: vargod_test
--

CREATE TABLE public.comparison_experiments (
    comparison_id uuid NOT NULL,
    experiment_id uuid NOT NULL,
    "position" integer NOT NULL
);


ALTER TABLE public.comparison_experiments OWNER TO vargod_test;

--
-- Name: comparisons; Type: TABLE; Schema: public; Owner: vargod_test
--

CREATE TABLE public.comparisons (
    id uuid NOT NULL,
    name character varying(255),
    created_at timestamp with time zone NOT NULL,
    user_id uuid
);


ALTER TABLE public.comparisons OWNER TO vargod_test;

--
-- Name: experiments; Type: TABLE; Schema: public; Owner: vargod_test
--

CREATE TABLE public.experiments (
    id uuid NOT NULL,
    name character varying(255),
    status character varying(20) NOT NULL,
    is_public boolean DEFAULT false NOT NULL,
    created_at timestamp with time zone NOT NULL,
    user_id uuid,
    model_template_id uuid NOT NULL,
    validator_snapshot text DEFAULT '[]'::text NOT NULL
);


ALTER TABLE public.experiments OWNER TO vargod_test;

--
-- Name: flyway_schema_history; Type: TABLE; Schema: public; Owner: vargod_test
--

CREATE TABLE public.flyway_schema_history (
    installed_rank integer NOT NULL,
    version character varying(50),
    description character varying(200) NOT NULL,
    type character varying(20) NOT NULL,
    script character varying(1000) NOT NULL,
    checksum integer,
    installed_by character varying(100) NOT NULL,
    installed_on timestamp without time zone DEFAULT now() NOT NULL,
    execution_time integer NOT NULL,
    success boolean NOT NULL
);


ALTER TABLE public.flyway_schema_history OWNER TO vargod_test;

--
-- Name: model_templates; Type: TABLE; Schema: public; Owner: vargod_test
--

CREATE TABLE public.model_templates (
    id uuid NOT NULL,
    code character varying(50) NOT NULL,
    name character varying(255) NOT NULL,
    description text,
    solver_type character varying(20) NOT NULL,
    recommended_max_step double precision,
    recommended_rel_tol double precision,
    recommended_abs_tol double precision
);


ALTER TABLE public.model_templates OWNER TO vargod_test;

--
-- Name: parameter_sets; Type: TABLE; Schema: public; Owner: vargod_test
--

CREATE TABLE public.parameter_sets (
    id uuid NOT NULL,
    "values" text NOT NULL,
    t_start double precision NOT NULL,
    t_end double precision NOT NULL,
    step double precision NOT NULL,
    experiment_id uuid NOT NULL
);


ALTER TABLE public.parameter_sets OWNER TO vargod_test;

--
-- Name: simulation_results; Type: TABLE; Schema: public; Owner: vargod_test
--

CREATE TABLE public.simulation_results (
    id uuid NOT NULL,
    data text NOT NULL,
    created_at timestamp with time zone NOT NULL,
    experiment_id uuid NOT NULL
);


ALTER TABLE public.simulation_results OWNER TO vargod_test;

--
-- Name: users; Type: TABLE; Schema: public; Owner: vargod_test
--

CREATE TABLE public.users (
    id uuid NOT NULL,
    email character varying(255) NOT NULL,
    password_hash character varying(72) NOT NULL,
    role character varying(20) NOT NULL,
    created_at timestamp with time zone NOT NULL
);


ALTER TABLE public.users OWNER TO vargod_test;

--
-- Name: validators; Type: TABLE; Schema: public; Owner: vargod_test
--

CREATE TABLE public.validators (
    id uuid NOT NULL,
    name character varying(255) NOT NULL,
    check_type character varying(20) NOT NULL,
    target_kind character varying(20) NOT NULL,
    target_field character varying(100) NOT NULL,
    rules text NOT NULL,
    model_template_id uuid,
    created_at timestamp with time zone DEFAULT now() NOT NULL,
    updated_at timestamp with time zone DEFAULT now() NOT NULL,
    created_by uuid
);


ALTER TABLE public.validators OWNER TO vargod_test;

--
-- Name: audit_log audit_log_pkey; Type: CONSTRAINT; Schema: public; Owner: vargod_test
--

ALTER TABLE ONLY public.audit_log
    ADD CONSTRAINT audit_log_pkey PRIMARY KEY (id);


--
-- Name: comparison_experiments comparison_experiments_pkey; Type: CONSTRAINT; Schema: public; Owner: vargod_test
--

ALTER TABLE ONLY public.comparison_experiments
    ADD CONSTRAINT comparison_experiments_pkey PRIMARY KEY (comparison_id, experiment_id);


--
-- Name: comparisons comparisons_pkey; Type: CONSTRAINT; Schema: public; Owner: vargod_test
--

ALTER TABLE ONLY public.comparisons
    ADD CONSTRAINT comparisons_pkey PRIMARY KEY (id);


--
-- Name: experiments experiments_pkey; Type: CONSTRAINT; Schema: public; Owner: vargod_test
--

ALTER TABLE ONLY public.experiments
    ADD CONSTRAINT experiments_pkey PRIMARY KEY (id);


--
-- Name: flyway_schema_history flyway_schema_history_pk; Type: CONSTRAINT; Schema: public; Owner: vargod_test
--

ALTER TABLE ONLY public.flyway_schema_history
    ADD CONSTRAINT flyway_schema_history_pk PRIMARY KEY (installed_rank);


--
-- Name: model_templates model_templates_code_key; Type: CONSTRAINT; Schema: public; Owner: vargod_test
--

ALTER TABLE ONLY public.model_templates
    ADD CONSTRAINT model_templates_code_key UNIQUE (code);


--
-- Name: model_templates model_templates_pkey; Type: CONSTRAINT; Schema: public; Owner: vargod_test
--

ALTER TABLE ONLY public.model_templates
    ADD CONSTRAINT model_templates_pkey PRIMARY KEY (id);


--
-- Name: parameter_sets parameter_sets_experiment_id_key; Type: CONSTRAINT; Schema: public; Owner: vargod_test
--

ALTER TABLE ONLY public.parameter_sets
    ADD CONSTRAINT parameter_sets_experiment_id_key UNIQUE (experiment_id);


--
-- Name: parameter_sets parameter_sets_pkey; Type: CONSTRAINT; Schema: public; Owner: vargod_test
--

ALTER TABLE ONLY public.parameter_sets
    ADD CONSTRAINT parameter_sets_pkey PRIMARY KEY (id);


--
-- Name: simulation_results simulation_results_experiment_id_key; Type: CONSTRAINT; Schema: public; Owner: vargod_test
--

ALTER TABLE ONLY public.simulation_results
    ADD CONSTRAINT simulation_results_experiment_id_key UNIQUE (experiment_id);


--
-- Name: simulation_results simulation_results_pkey; Type: CONSTRAINT; Schema: public; Owner: vargod_test
--

ALTER TABLE ONLY public.simulation_results
    ADD CONSTRAINT simulation_results_pkey PRIMARY KEY (id);


--
-- Name: users users_pkey; Type: CONSTRAINT; Schema: public; Owner: vargod_test
--

ALTER TABLE ONLY public.users
    ADD CONSTRAINT users_pkey PRIMARY KEY (id);


--
-- Name: validators validators_pkey; Type: CONSTRAINT; Schema: public; Owner: vargod_test
--

ALTER TABLE ONLY public.validators
    ADD CONSTRAINT validators_pkey PRIMARY KEY (id);


--
-- Name: audit_log_action_idx; Type: INDEX; Schema: public; Owner: vargod_test
--

CREATE INDEX audit_log_action_idx ON public.audit_log USING btree (action);


--
-- Name: audit_log_created_at_idx; Type: INDEX; Schema: public; Owner: vargod_test
--

CREATE INDEX audit_log_created_at_idx ON public.audit_log USING btree (created_at DESC);


--
-- Name: audit_log_user_id_idx; Type: INDEX; Schema: public; Owner: vargod_test
--

CREATE INDEX audit_log_user_id_idx ON public.audit_log USING btree (user_id);


--
-- Name: flyway_schema_history_s_idx; Type: INDEX; Schema: public; Owner: vargod_test
--

CREATE INDEX flyway_schema_history_s_idx ON public.flyway_schema_history USING btree (success);


--
-- Name: users_email_lower_uniq; Type: INDEX; Schema: public; Owner: vargod_test
--

CREATE UNIQUE INDEX users_email_lower_uniq ON public.users USING btree (lower((email)::text));


--
-- Name: users_role_idx; Type: INDEX; Schema: public; Owner: vargod_test
--

CREATE INDEX users_role_idx ON public.users USING btree (role);


--
-- Name: audit_log audit_log_user_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: vargod_test
--

ALTER TABLE ONLY public.audit_log
    ADD CONSTRAINT audit_log_user_id_fkey FOREIGN KEY (user_id) REFERENCES public.users(id) ON DELETE SET NULL;


--
-- Name: comparison_experiments comparison_experiments_comparison_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: vargod_test
--

ALTER TABLE ONLY public.comparison_experiments
    ADD CONSTRAINT comparison_experiments_comparison_id_fkey FOREIGN KEY (comparison_id) REFERENCES public.comparisons(id) ON DELETE CASCADE;


--
-- Name: comparison_experiments comparison_experiments_experiment_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: vargod_test
--

ALTER TABLE ONLY public.comparison_experiments
    ADD CONSTRAINT comparison_experiments_experiment_id_fkey FOREIGN KEY (experiment_id) REFERENCES public.experiments(id) ON DELETE CASCADE;


--
-- Name: comparisons comparisons_user_id_fk; Type: FK CONSTRAINT; Schema: public; Owner: vargod_test
--

ALTER TABLE ONLY public.comparisons
    ADD CONSTRAINT comparisons_user_id_fk FOREIGN KEY (user_id) REFERENCES public.users(id) ON DELETE SET NULL;


--
-- Name: experiments experiments_model_template_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: vargod_test
--

ALTER TABLE ONLY public.experiments
    ADD CONSTRAINT experiments_model_template_id_fkey FOREIGN KEY (model_template_id) REFERENCES public.model_templates(id);


--
-- Name: experiments experiments_user_id_fk; Type: FK CONSTRAINT; Schema: public; Owner: vargod_test
--

ALTER TABLE ONLY public.experiments
    ADD CONSTRAINT experiments_user_id_fk FOREIGN KEY (user_id) REFERENCES public.users(id) ON DELETE SET NULL;


--
-- Name: parameter_sets parameter_sets_experiment_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: vargod_test
--

ALTER TABLE ONLY public.parameter_sets
    ADD CONSTRAINT parameter_sets_experiment_id_fkey FOREIGN KEY (experiment_id) REFERENCES public.experiments(id) ON DELETE CASCADE;


--
-- Name: simulation_results simulation_results_experiment_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: vargod_test
--

ALTER TABLE ONLY public.simulation_results
    ADD CONSTRAINT simulation_results_experiment_id_fkey FOREIGN KEY (experiment_id) REFERENCES public.experiments(id) ON DELETE CASCADE;


--
-- Name: validators validators_created_by_fkey; Type: FK CONSTRAINT; Schema: public; Owner: vargod_test
--

ALTER TABLE ONLY public.validators
    ADD CONSTRAINT validators_created_by_fkey FOREIGN KEY (created_by) REFERENCES public.users(id) ON DELETE SET NULL;


--
-- Name: validators validators_model_template_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: vargod_test
--

ALTER TABLE ONLY public.validators
    ADD CONSTRAINT validators_model_template_id_fkey FOREIGN KEY (model_template_id) REFERENCES public.model_templates(id) ON DELETE CASCADE;


--
-- PostgreSQL database dump complete
--

\unrestrict hTzdMP5R0SAbe77mpkJWAVxnr19NDl50vtywShMVe86WVl30VVCdlpvPo0GfGVi

