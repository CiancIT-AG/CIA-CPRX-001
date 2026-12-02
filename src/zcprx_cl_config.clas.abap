CLASS zcprx_cl_config DEFINITION PUBLIC FINAL CREATE PUBLIC.
  PUBLIC SECTION.
    TYPES tt_values TYPE STANDARD TABLE OF string WITH EMPTY KEY.

    CONSTANTS:
      BEGIN OF c_param,
        " Praxedo SOAP v6 / REST v1 (Pfade relativ zum Host im Kommunikationssystem)
        prx_soap_path        TYPE c LENGTH 30 VALUE 'PRX_SOAP_PATH',
        prx_rest_path        TYPE c LENGTH 30 VALUE 'PRX_REST_PATH',
        prx_event_type       TYPE c LENGTH 30 VALUE 'PRX_EVENT_TYPE',
        prx_event_duration   TYPE c LENGTH 30 VALUE 'PRX_EVENT_DURATION',
        prx_agent_id_type    TYPE c LENGTH 30 VALUE 'PRX_AGENT_ID_TYPE',
        prx_populate         TYPE c LENGTH 30 VALUE 'PRX_POPULATE',
        prx_search_dates     TYPE c LENGTH 30 VALUE 'PRX_SEARCH_DATES',
        prx_batch_size       TYPE c LENGTH 30 VALUE 'PRX_BATCH_SIZE',
        prx_uuid_key         TYPE c LENGTH 30 VALUE 'PRX_UUID_KEY',
        prx_cancel_mode      TYPE c LENGTH 30 VALUE 'PRX_CANCEL_MODE',
        activity_types       TYPE c LENGTH 30 VALUE 'ACTIVITY_TYPES',
        activity_products    TYPE c LENGTH 30 VALUE 'ACTIVITY_PRODUCTS',
        activity_validated   TYPE c LENGTH 30 VALUE 'ACTIVITY_VALIDATED',
        default_item_cat     TYPE c LENGTH 30 VALUE 'DEFAULT_ITEM_CAT',
        " Bericht (PDF) -> Anlage am Serviceauftrag
        report_statuses      TYPE c LENGTH 30 VALUE 'REPORT_STATUSES',
        report_path          TYPE c LENGTH 30 VALUE 'REPORT_PATH',
        attach_api_path      TYPE c LENGTH 30 VALUE 'ATTACH_API_PATH',
        attach_object_type   TYPE c LENGTH 30 VALUE 'ATTACH_OBJECT_TYPE',
        " SAP-Loopback-APIs (Service Order / Service Confirmation)
        so_api_path          TYPE c LENGTH 30 VALUE 'SO_API_PATH',
        so_changed_field     TYPE c LENGTH 30 VALUE 'SO_CHANGED_FIELD',
        conf_api_path        TYPE c LENGTH 30 VALUE 'CONF_API_PATH',
        conf_type            TYPE c LENGTH 30 VALUE 'CONF_TYPE',
        conf_itemcat_time    TYPE c LENGTH 30 VALUE 'CONF_ITEMCAT_TIME',
        conf_itemcat_mat     TYPE c LENGTH 30 VALUE 'CONF_ITEMCAT_MAT',
        conf_completed_field TYPE c LENGTH 30 VALUE 'CONF_COMPLETED_FIELD',
        default_srv_product  TYPE c LENGTH 30 VALUE 'DEFAULT_SRV_PRODUCT',
        " Filter
        relevant_so_types    TYPE c LENGTH 30 VALUE 'RELEVANT_SO_TYPES',
        relevant_item_cats   TYPE c LENGTH 30 VALUE 'RELEVANT_ITEM_CATS',
        product_types        TYPE c LENGTH 30 VALUE 'PRODUCT_TYPES',
        completed_statuses   TYPE c LENGTH 30 VALUE 'COMPLETED_STATUSES',
        " Laufzeit
        last_fetch_ts        TYPE c LENGTH 30 VALUE 'LAST_FETCH_TS',
        last_delta_ts        TYPE c LENGTH 30 VALUE 'LAST_DELTA_TS',
        max_retries          TYPE c LENGTH 30 VALUE 'MAX_RETRIES',
        package_size         TYPE c LENGTH 30 VALUE 'PACKAGE_SIZE',
        " Mail-Alerting
        alert_active         TYPE c LENGTH 30 VALUE 'ALERT_ACTIVE',
        alert_recipients     TYPE c LENGTH 30 VALUE 'ALERT_RECIPIENTS',
        alert_sender         TYPE c LENGTH 30 VALUE 'ALERT_SENDER',
        alert_throttle_min   TYPE c LENGTH 30 VALUE 'ALERT_THROTTLE_MIN',
        alert_ts_prefix      TYPE c LENGTH 30 VALUE 'ALERT_TS_',
        " Installation: eingeplante Jobs ('JOB_<NAME>' = Jobname;Jobcount)
        job_prefix           TYPE c LENGTH 30 VALUE 'JOB_',
        " Queue: Backoff/Timeout
        retry_base_min       TYPE c LENGTH 30 VALUE 'RETRY_BASE_MIN',
        retry_max_min        TYPE c LENGTH 30 VALUE 'RETRY_MAX_MIN',
        running_timeout_min  TYPE c LENGTH 30 VALUE 'RUNNING_TIMEOUT_MIN',
        fetch_overlap_min    TYPE c LENGTH 30 VALUE 'FETCH_OVERLAP_MIN',
        fetch_initial_days   TYPE c LENGTH 30 VALUE 'FETCH_INITIAL_DAYS',
        prx_search_days      TYPE c LENGTH 30 VALUE 'PRX_SEARCH_DAYS',
        prx_event_scope      TYPE c LENGTH 30 VALUE 'PRX_EVENT_SCOPE',
        conf_time_unit       TYPE c LENGTH 30 VALUE 'CONF_TIME_UNIT',
        default_srv_employee TYPE c LENGTH 30 VALUE 'DEFAULT_SRV_EMPLOYEE',
        technician_map       TYPE c LENGTH 30 VALUE 'TECHNICIAN_MAP',
        main_item_cats       TYPE c LENGTH 30 VALUE 'MAIN_ITEM_CATS',
      END OF c_param.

    TYPES:
      BEGIN OF ty_default,
        param       TYPE c LENGTH 30,
        value       TYPE string,
        description TYPE string,
        technical   TYPE abap_bool,
      END OF ty_default,
      tt_default TYPE STANDARD TABLE OF ty_default WITH EMPTY KEY.

    "! Ausgelieferte Standardwerte (gleich für alle Kunden). Kundenspezifisch
    "! sind nur die Werte, die das Installationsprotokoll als "prüfen" meldet.
    CLASS-METHODS get_defaults
      RETURNING VALUE(rt_defaults) TYPE tt_default.

    "! Beschreibung eines Parameters für die Pflege-App
    CLASS-METHODS describe
      IMPORTING iv_param       TYPE csequence
      RETURNING VALUE(rv_text) TYPE string.

    CONSTANTS:
      BEGIN OF c_category,
        technical   TYPE c LENGTH 12 VALUE 'TECHNICAL',
        customizing TYPE c LENGTH 12 VALUE 'CUSTOMIZING',
      END OF c_category.

    "! TECHNICAL: vom Adapter verwaltet, in der Pflege-App nicht änderbar
    "! (technische Standardwerte und Laufzeitwerte); sonst CUSTOMIZING
    CLASS-METHODS category
      IMPORTING iv_param           TYPE csequence
      RETURNING VALUE(rv_category) TYPE string.

    "! Schreibt fehlende Standardwerte in ZCPRXCFG (vorhandene bleiben)
    CLASS-METHODS init_defaults
      RETURNING VALUE(rv_inserted) TYPE i.

    CLASS-METHODS get
      IMPORTING iv_param        TYPE csequence
                iv_default      TYPE csequence OPTIONAL
      RETURNING VALUE(rv_value) TYPE string.

    "! Kommagetrennte Werteliste, z. B. 'SVO1,SVO2'
    CLASS-METHODS get_list
      IMPORTING iv_param         TYPE csequence
      RETURNING VALUE(rt_values) TYPE tt_values.

    "! Schreibt Wert; Commit durch Aufrufer
    CLASS-METHODS set
      IMPORTING iv_param TYPE csequence
                iv_value TYPE csequence.

    "! Puffer verwerfen (z. B. nach Pflege in der App während eines langen Laufs)
    CLASS-METHODS refresh.

    "! Nicht mehr verwendete Parameter (REST-Pfade vor SOAP-Umstellung) löschen
    CLASS-METHODS delete_obsolete
      RETURNING VALUE(rv_deleted) TYPE i.

    "! Ganzzahliger Parameter; ungültig/leer -> Standardwert, mind. iv_min
    CLASS-METHODS get_int
      IMPORTING iv_param        TYPE csequence
                iv_min          TYPE i DEFAULT 0
      RETURNING VALUE(rv_value) TYPE i.

  PRIVATE SECTION.
    TYPES tt_cache TYPE HASHED TABLE OF zcprxcfg WITH UNIQUE KEY param.
    CLASS-DATA gt_cache  TYPE tt_cache.
    CLASS-DATA gv_loaded TYPE abap_bool.

    "! Laufzeitwerte (Zeitstempel, Jobnummern) nie puffern
    CLASS-METHODS is_volatile
      IMPORTING iv_param         TYPE csequence
      RETURNING VALUE(rv_result) TYPE abap_bool.
ENDCLASS.

CLASS zcprx_cl_config IMPLEMENTATION.

  METHOD get.
    DATA lv_value TYPE zcprxcfg-value.
    DATA(lv_param) = CONV zcprxcfg-param( iv_param ).

    IF is_volatile( lv_param ) = abap_true.
      SELECT SINGLE value FROM zcprxcfg WHERE param = @lv_param INTO @lv_value.
    ELSE.
      IF gv_loaded = abap_false.
        SELECT * FROM zcprxcfg INTO TABLE @gt_cache.
        gv_loaded = abap_true.
      ENDIF.
      lv_value = VALUE #( gt_cache[ param = lv_param ]-value OPTIONAL ).
    ENDIF.

    IF lv_value IS NOT INITIAL.
      rv_value = condense( lv_value ).
    ELSEIF iv_default IS SUPPLIED.
      rv_value = iv_default.
    ELSE.
      " Fallback: ausgelieferter Standardwert
      READ TABLE get_defaults( ) INTO DATA(ls_default) WITH KEY param = lv_param.
      rv_value = ls_default-value.
    ENDIF.
  ENDMETHOD.

  METHOD get_defaults.
    rt_defaults = VALUE #(
      ( param = c_param-prx_soap_path value = `/eTech/services/cxf/v6`
        description = `Pfad der Praxedo-SOAP-v6-Services (Manager-Name wird angehängt)`
        technical = abap_true )
      ( param = c_param-prx_rest_path value = `/eTech/rest/api/v1`
        description = `Pfad der Praxedo-REST-v1-API (für den PDF-Bericht)`
        technical = abap_true )
      ( param = c_param-prx_event_type value = ``
        description = `Pflicht: Code der Praxedo-Einsatzart für neue Einsätze, z. B. SE (nicht die Einsatznummer)` )
      ( param = c_param-prx_event_duration value = `60`
        description = `Dauer eines Einsatzes in Minuten, wenn der Serviceauftrag keinen Planzeitraum hat` )
      ( param = c_param-prx_agent_id_type value = `praxedoEntityId`
        description = `Art der Techniker-ID beim Einplanen: praxedoEntityId oder externalEntityId` )
      ( param = c_param-prx_populate value = `coreData,qualificationData,completionData.items,completionData.lifecycleTransitionDate`
        description = `Datenbereiche, die beim Lesen von Einsätzen aus Praxedo angefordert werden`
        technical = abap_true )
      ( param = c_param-prx_search_dates value = `completionDate,validationDate`
        description = `Datumsarten für die Suche abgeschlossener Einsätze (completionDate, validationDate)`
        technical = abap_true )
      ( param = c_param-prx_batch_size value = `50`
        description = `Anzahl Einträge je Praxedo-Aufruf (Seitengröße)`
        technical = abap_true )
      ( param = c_param-prx_uuid_key value = `uuid`
        description = `Schlüssel der Praxedo-Erweiterung mit der Einsatz-UUID (für den PDF-Bericht)`
        technical = abap_true )
      ( param = c_param-prx_cancel_mode value = `CANCEL`
        description = `Storno in Praxedo: CANCEL (abbrechen) oder DELETE (löschen)` )
      ( param = c_param-activity_types value = ``
        description = `Praxedo-Aktivitätstypen, die als Zeiten übernommen werden (leer = alle)` )
      ( param = c_param-activity_products value = ``
        description = `Leistungsartikel je Praxedo-Aktivitätstyp, Format TYP=ARTIKEL,TYP=ARTIKEL` )
      ( param = c_param-activity_validated value = ``
        description = `Nur validierte Aktivitäten übernehmen: leer = alle, true, false` )
      ( param = c_param-default_item_cat value = ``
        description = `Praxedo-Artikelkategorie für Artikel ohne Zuordnung` )
      ( param = c_param-report_statuses value = `VALIDATED`
        description = `Praxedo-Status, ab dem der PDF-Bericht an den Serviceauftrag gehängt wird` )
      ( param = c_param-report_path value = `/workOrder/uuid:{UUID}/render`
        description = `Pfad des PDF-Berichts in der REST-API ({UUID} und {CODE} werden ersetzt)`
        technical = abap_true )
      ( param = c_param-attach_api_path value = `/sap/opu/odata/sap/API_CV_ATTACHMENT_SRV`
        description = `SAP-API für Anlagen (Bericht an den Serviceauftrag hängen)`
        technical = abap_true )
      ( param = c_param-attach_object_type value = `BUS2000116`
        description = `SAP-Objekttyp des Serviceauftrags für Anlagen`
        technical = abap_true )
      ( param = c_param-so_api_path value = `/sap/opu/odata/sap/API_SERVICE_ORDER_SRV`
        description = `SAP-API für Serviceaufträge`
        technical = abap_true )
      ( param = c_param-so_changed_field value = `ServiceDocChangedDateTime`
        description = `Änderungszeitstempel in A_ServiceOrder für die Delta-Abfrage (OUTBOUND)`
        technical = abap_true )
      ( param = c_param-conf_api_path value = `/sap/opu/odata/sap/API_SERVICE_CONFIRMATION_SRV`
        description = `SAP-API für Servicebestätigungen`
        technical = abap_true )
      ( param = c_param-conf_type value = `SVC1`
        description = `Vorgangsart der Servicebestätigung, z. B. SVC1` )
      ( param = c_param-conf_itemcat_time value = ``
        description = `Positionstyp für Zeiten in der Bestätigung (leer = SAP ermittelt ihn aus der Bezugsposition)` )
      ( param = c_param-conf_itemcat_mat value = ``
        description = `Positionstyp für Material in der Bestätigung (leer = SAP ermittelt ihn)` )
      ( param = c_param-conf_completed_field value = ``
        description = `API-Feld, mit dem die Bestätigung direkt abgeschlossen wird (leer = Bestätigung bleibt offen)` )
      ( param = c_param-default_srv_product value = ``
        description = `Leistungsartikel für Zeiten ohne Zuordnung (leer = Produkt der Bezugsposition)` )
      ( param = c_param-relevant_so_types value = ``
        description = `Serviceauftragsarten, die nach Praxedo gehen (leer = alle)` )
      ( param = c_param-relevant_item_cats value = ``
        description = `Positionstypen, die nach Praxedo gehen (leer = alle)` )
      ( param = c_param-product_types value = ``
        description = `Artikelarten für die Artikelübertragung (Job PRODUCTS, leer = alle)` )
      ( param = c_param-completed_statuses value = `COMPLETED,VALIDATED`
        description = `Praxedo-Status, bei denen Zeiten und Material zurückgeholt werden` )
      ( param = c_param-max_retries value = `5`
        description = `Maximale Wiederholungen eines fehlgeschlagenen Queue-Eintrags` )
      ( param = c_param-package_size value = `500`
        description = `Paketgröße für Massenverarbeitung (Stammdaten, Queue)`
        technical = abap_true )
      ( param = c_param-alert_active value = `X`
        description = `Fehler-Mails aktiv (X) oder aus (leer)` )
      ( param = c_param-alert_recipients value = ``
        description = `Empfänger der Fehler-Mails, durch Komma getrennt (leer = keine Mails)` )
      ( param = c_param-alert_sender value = ``
        description = `Absenderadresse der Fehler-Mails (freigegebene Mail-Domäne)` )
      ( param = c_param-alert_throttle_min value = `60`
        description = `Mindestabstand in Minuten zwischen zwei Fehler-Mails gleicher Art` )
      ( param = c_param-retry_base_min value = `5`
        description = `Wartezeit in Minuten vor der ersten Wiederholung (verdoppelt sich je Versuch)`
        technical = abap_true )
      ( param = c_param-retry_max_min value = `60`
        description = `Höchste Wartezeit in Minuten zwischen Wiederholungen`
        technical = abap_true )
      ( param = c_param-running_timeout_min value = `30`
        description = `Minuten, nach denen ein hängender Queue-Eintrag erneut verarbeitet wird`
        technical = abap_true )
      ( param = c_param-fetch_overlap_min value = `5`
        description = `Überlappung in Minuten beim Rückholen, damit nichts verloren geht`
        technical = abap_true )
      ( param = c_param-fetch_initial_days value = `30`
        description = `Erster Abruf aus Praxedo: so viele Tage zurück` )
      ( param = c_param-prx_search_days value = `7`
        description = `Zeitfenster in Tagen je Praxedo-Suche (Praxedo begrenzt den Zeitraum)`
        technical = abap_true )
      ( param = c_param-prx_event_scope value = `ORDER`
        description = `ORDER = ein Praxedo-Einsatz je Serviceauftrag, ITEM = je Position` )
      ( param = c_param-conf_time_unit value = ``
        description = `Einheit der Zeiten in der Bestätigung (leer = Einheit der Bezugsposition, z. B. HR; MIN wird umgerechnet)` )
      ( param = c_param-default_srv_employee value = ``
        description = `Geschäftspartner des ausführenden Mitarbeiters, wenn TECHNICIAN_MAP nicht greift` )
      ( param = c_param-technician_map value = ``
        description = `Praxedo-Techniker zu SAP-Geschäftspartner, Format AGENT=BP,AGENT=BP` )
      ( param = c_param-main_item_cats value = `SVP1,SRVP`
        description = `Positionstypen der Leistungsposition (Bezug für Einsatz und Zeiten bei ORDER), z. B. SVP1` ) ).
  ENDMETHOD.

  METHOD get_int.
    TRY.
        rv_value = CONV i( condense( get( iv_param ) ) ).
      CATCH cx_sy_conversion_error.
        DATA(lv_param) = CONV zcprxcfg-param( iv_param ).
        READ TABLE get_defaults( ) INTO DATA(ls_default) WITH KEY param = lv_param.
        TRY.
            rv_value = CONV i( ls_default-value ).
          CATCH cx_sy_conversion_error.
            rv_value = iv_min.
        ENDTRY.
    ENDTRY.
    rv_value = nmax( val1 = rv_value val2 = iv_min ).
  ENDMETHOD.

  METHOD refresh.
    CLEAR: gt_cache, gv_loaded.
  ENDMETHOD.

  METHOD is_volatile.
    DATA(lv_param) = to_upper( CONV string( iv_param ) ).
    rv_result = xsdbool( lv_param CP 'LAST_*'
                      OR lv_param CP |{ c_param-job_prefix }*|
                      OR lv_param CP |{ c_param-alert_ts_prefix }*| ).
  ENDMETHOD.

  METHOD init_defaults.
    DATA lv_now TYPE timestampl.
    GET TIME STAMP FIELD lv_now.
    SELECT param, value, description, category FROM zcprxcfg INTO TABLE @DATA(lt_existing).

    LOOP AT get_defaults( ) INTO DATA(ls_default).
      IF line_exists( lt_existing[ param = ls_default-param ] ).
        CONTINUE.
      ENDIF.
      INSERT zcprxcfg FROM @( VALUE #( param           = ls_default-param
                                          value           = ls_default-value
                                          description     = ls_default-description
                                          category        = category( ls_default-param )
                                          last_changed_at = lv_now ) ).
      IF sy-subrc = 0.
        rv_inserted += 1.
      ENDIF.
    ENDLOOP.

    " Beschreibung und Kategorie vorhandener Einträge aktuell halten. Kundenwerte bleiben;
    " technische Standardwerte verwaltet der Adapter (neuer Stand aus dem Code)
    DATA(lt_defaults) = get_defaults( ).
    LOOP AT lt_existing INTO DATA(ls_existing).
      DATA(lv_description) = CONV zcprxcfg-description( describe( ls_existing-param ) ).
      DATA(lv_category)    = CONV zcprxcfg-category( category( ls_existing-param ) ).
      DATA(lv_value)       = ls_existing-value.
      READ TABLE lt_defaults INTO DATA(ls_tech) WITH KEY param = ls_existing-param technical = abap_true.
      IF sy-subrc = 0.
        lv_value = ls_tech-value.
      ENDIF.
      IF lv_description <> ls_existing-description OR lv_category <> ls_existing-category OR lv_value <> ls_existing-value.
        UPDATE zcprxcfg SET description     = @lv_description,
                                category        = @lv_category,
                                value           = @lv_value,
                                last_changed_at = @lv_now
          WHERE param = @ls_existing-param.
      ENDIF.
    ENDLOOP.
    refresh( ).
  ENDMETHOD.

  METHOD category.
    DATA(lv_param) = CONV ty_default-param( to_upper( condense( CONV string( iv_param ) ) ) ).
    DATA(lt_defaults) = get_defaults( ).
    rv_category = COND #( WHEN line_exists( lt_defaults[ param = lv_param technical = abap_true ] )
                            OR is_volatile( lv_param ) = abap_true
                          THEN c_category-technical
                          ELSE c_category-customizing ).
  ENDMETHOD.

  METHOD describe.
    DATA(lv_param) = to_upper( condense( CONV string( iv_param ) ) ).
    DATA(lt_defaults) = get_defaults( ).
    rv_text = VALUE #( lt_defaults[ param = lv_param ]-description OPTIONAL ).
    CHECK rv_text IS INITIAL.
    rv_text = COND #( WHEN lv_param = c_param-last_fetch_ts THEN `Zeitpunkt des letzten Rückholens aus Praxedo (vom Adapter gesetzt)`
                      WHEN lv_param = c_param-last_delta_ts THEN `Zeitpunkt der letzten Delta-Abfrage der Serviceaufträge (vom Adapter gesetzt)`
                      WHEN lv_param CP |{ c_param-job_prefix }*| THEN `Eingeplanter Job (Name;Zähler), vom Job SETUP gesetzt – nicht ändern`
                      WHEN lv_param CP |{ c_param-alert_ts_prefix }*| THEN `Zeitpunkt der letzten Fehler-Mail dieser Art (Drosselung, vom Adapter gesetzt)`
                      WHEN lv_param CP 'LAST_*' THEN `Laufzeitwert (vom Adapter gesetzt)` ).
  ENDMETHOD.

  METHOD delete_obsolete.
    DELETE FROM zcprxcfg WHERE param LIKE 'PATH\_%' ESCAPE '\' OR param = 'REPORT_ID'.
    rv_deleted = sy-dbcnt.
    " Alter Standardwert existiert in A_ServiceOrder nicht
    UPDATE zcprxcfg SET value = 'ServiceDocChangedDateTime'
      WHERE param = 'SO_CHANGED_FIELD' AND value = 'LastChangeDateTime'.
    rv_deleted = rv_deleted + sy-dbcnt.
    refresh( ).
  ENDMETHOD.

  METHOD get_list.
    DATA(lv_value) = get( iv_param ).
    CHECK lv_value IS NOT INITIAL.
    SPLIT lv_value AT ',' INTO TABLE rt_values.
    LOOP AT rt_values ASSIGNING FIELD-SYMBOL(<lv_value>).
      <lv_value> = condense( <lv_value> ).
    ENDLOOP.
    DELETE rt_values WHERE table_line IS INITIAL.
  ENDMETHOD.

  METHOD set.
    DATA lv_now TYPE timestampl.
    GET TIME STAMP FIELD lv_now.
    DATA(ls_row) = VALUE zcprxcfg( param           = iv_param
                                       value           = iv_value
                                       description     = describe( iv_param )
                                       category        = category( iv_param )
                                       last_changed_at = lv_now ).
    MODIFY zcprxcfg FROM @ls_row.
    IF gv_loaded = abap_true AND is_volatile( iv_param ) = abap_false.
      DELETE gt_cache WHERE param = ls_row-param.
      INSERT ls_row INTO TABLE gt_cache.
    ENDIF.
  ENDMETHOD.

ENDCLASS.

