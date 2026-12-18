-------------------------------------------------------------------------------
-------------------------------------------------------------------------------
-- DBMS_GVT Package Specification
-------------------------------------------------------------------------------
-------------------------------------------------------------------------------
 
CREATE OR REPLACE PACKAGE DBMS_GVT
  AUTHID CURRENT_USER IS
 -----------------------------------------------------------------------------
 -- VERTEX_LATERAL_STRING - prepare vertex query string in LATERAL()
 -----------------------------------------------------------------------------
  FUNCTION PROPERTIES_LATERAL_STRING_AS_CLOB (
    DB_TABLE_NAME_LIST SYS.ODCIVARCHAR2LIST,
    DB_OBJECT_OWNER_LIST SYS.ODCIVARCHAR2LIST,
    GRAPH_VIZ_TABLE_NAME IN VARCHAR2,
    VERTEX_ID_COL_NAME IN VARCHAR2,
    GRAPHNAME IN VARCHAR2,
    GRAPHOWNER IN VARCHAR2,
    ELEMENT_TYPE IN VARCHAR2
  ) RETURN CLOB;

  FUNCTION GET_VERSION RETURN VARCHAR2;

 ----------------------------------------------------------------------------- 
 -- BUILD_JSON - prepare JSON result from vertex_id and edge_id tables
 ----------------------------------------------------------------------------- 
  FUNCTION BUILD_JSON_USING_JSON_ARRAY(
    VERTEX_TABLE JSON_ARRAY_T,
    EDGE_TABLE JSON_ARRAY_T,
    COUNTER NUMBER,
    GRAPHNAME VARCHAR2,
    GRAPHOWNER VARCHAR2
) RETURN CLOB
  ACCESSIBLE BY (FUNCTION ORA_GRAPH_BUILD_JSON_USING_JSON_ARRAY);
  
END DBMS_GVT;
/
-------------------------------------------------------------------------------
-------------------------------------------------------------------------------
-- DBMS_GVT Package Specification
-------------------------------------------------------------------------------
-------------------------------------------------------------------------------
CREATE OR REPLACE PACKAGE BODY DBMS_GVT IS
  M_VCSIZ_4K  CONSTANT PLS_INTEGER := 4000;

  -- Quote metadata values for generated SQL, doubling embedded apostrophes.
  FUNCTION QUOTE_SQL_LITERAL(
    P_VALUE IN VARCHAR2
  ) RETURN VARCHAR2 IS
  BEGIN
    RETURN '''' || REPLACE(P_VALUE, '''', '''''') || '''';
  END QUOTE_SQL_LITERAL;

 -----------------------------------------------------------------------------
 -- VERTEX_LATERAL_STRING - prepare vertex query string in LATERAL()
 -----------------------------------------------------------------------------

  FUNCTION GET_VERSION RETURN VARCHAR2 IS
  BEGIN
    RETURN '27.1.0 (2026-12-17T23:52:50.844701329Z, build: 5e605aa90)';
  END GET_VERSION;

  FUNCTION PROPERTIES_LATERAL_STRING_AS_CLOB (
    DB_TABLE_NAME_LIST SYS.ODCIVARCHAR2LIST,
    DB_OBJECT_OWNER_LIST SYS.ODCIVARCHAR2LIST,
    GRAPH_VIZ_TABLE_NAME IN VARCHAR2,
    VERTEX_ID_COL_NAME IN VARCHAR2,
    GRAPHNAME IN VARCHAR2,
    GRAPHOWNER IN VARCHAR2,
    ELEMENT_TYPE IN VARCHAR2
  ) RETURN CLOB IS
    LATERAL_QUERY_STRING               CLOB := '';
    COLUMN_NAMES                       SYS.ODCIVARCHAR2LIST;
    OBJECT_NAMES                       SYS.ODCIVARCHAR2LIST;
    PROPERTY_NAMES                     SYS.ODCIVARCHAR2LIST;
    TYPE STRING_LIST_TYPE IS
      TABLE OF VARCHAR2(M_VCSIZ_4K) INDEX BY PLS_INTEGER;
    TYPE VARCHARLIST_TABLE IS
      TABLE OF STRING_LIST_TYPE INDEX BY VARCHAR2(M_VCSIZ_4K);
    TYPE STRING_INDEX_BY_STRING IS
      TABLE OF VARCHAR2(M_VCSIZ_4K) INDEX BY VARCHAR(M_VCSIZ_4K);
    ELEMENT_TABLE_COLUMN_NAME          VARCHARLIST_TABLE; 
    ELEMENT_TABLE_PROPERTY_NAME        VARCHARLIST_TABLE; 
    ELEMENT_TO_KEY_LIST_TABLE          VARCHARLIST_TABLE; 
    COLUMN_EXPRESSION                  VARCHAR2(M_VCSIZ_4K);
    COLUMN_NAME                        VARCHAR2(M_VCSIZ_4K);
    ELEMENTNAMES                       SYS.ODCIVARCHAR2LIST;
    KEY_LIST                           SYS.ODCIVARCHAR2LIST;
    JSON_CONDITION_STRING              CLOB;
    ALL_QUERY_STRING                   CLOB := '';
    COLUMN_EXPRESSIONS                 SYS.ODCIVARCHAR2LIST;
    COLUMN_EXPRESSION_LIST             VARCHARLIST_TABLE;
    P1                                 INT;
    P2                                 INT;
    P3                                 INT;
    COLUMN_NAMES_FOR_EACH_ELEMENT       STRING_LIST_TYPE;
    PROPERTY_NAMES_FOR_EACH_ELEMENT     STRING_LIST_TYPE;
    PROPERTY_NAMES_FOR_EACH_ELEMENT_INDEXED_BY_STRING    STRING_INDEX_BY_STRING;
    COLUMN_EXPRESSIONS_FOR_EACH_ELEMENT STRING_LIST_TYPE;
    KEY_LIST_FOR_EACH_ELEMENT           STRING_LIST_TYPE;
    OBJECT_TO_ELEMENTS                 VARCHARLIST_TABLE; 
    ELEMENTS_FOR_EACH_OBJECT           STRING_LIST_TYPE;
    LABELS                             SYS.ODCIVARCHAR2LIST;
    LABELS_FOR_EACH_ELEMENT            STRING_LIST_TYPE;
    ELEMENT_TO_LABELS                  VARCHARLIST_TABLE;
    LABELS_STRING                      CLOB;
    EDGE_KEYS                          SYS.ODCIVARCHAR2LIST;
    VERTEX_TAB_NAMES                   SYS.ODCIVARCHAR2LIST;
    VERTEX_ELEMENT_NAMES               SYS.ODCIVARCHAR2LIST;
    VERTEX_KEYS                        SYS.ODCIVARCHAR2LIST;
    VERTEX_OBJECT_NAMES                SYS.ODCIVARCHAR2LIST;
    VERTEX_OBJECT_OWNERS               SYS.ODCIVARCHAR2LIST;
    EDGE_TAB_NAMES                     SYS.ODCIVARCHAR2LIST;
    SRC_VERTEX_TAB_NAME_TABLE          STRING_INDEX_BY_STRING;
    SRC_VERTEX_OBJECT_NAME_TABLE       STRING_INDEX_BY_STRING;
    SRC_VERTEX_OBJECT_OWNER_TABLE      STRING_INDEX_BY_STRING;
    DEST_VERTEX_TAB_NAME_TABLE         STRING_INDEX_BY_STRING;
    DEST_VERTEX_OBJECT_NAME_TABLE      STRING_INDEX_BY_STRING;
    DEST_VERTEX_OBJECT_OWNER_TABLE     STRING_INDEX_BY_STRING;
    EDGE_COL_NAME                      SYS.ODCIVARCHAR2LIST;
    VERTEX_COL_NAME                    SYS.ODCIVARCHAR2LIST;
    EDGE_END_LIST                      SYS.ODCIVARCHAR2LIST;
    EDGE_ELEMENT_NAMES                 SYS.ODCIVARCHAR2LIST;
    SRC_EDGE_COL_NAME_TABLE            VARCHARLIST_TABLE;
    SRC_VERTEX_COL_NAME_TABLE          VARCHARLIST_TABLE;
    DEST_EDGE_COL_NAME_TABLE           VARCHARLIST_TABLE;
    DEST_VERTEX_COL_NAME_TABLE         VARCHARLIST_TABLE;
    EDGE_TO_KEYS_TABLE                 VARCHARLIST_TABLE;
    VERTEX_KEYS_TABLE                  VARCHARLIST_TABLE;
    SRC_JSON_STRING                    CLOB;
    DEST_JSON_STRING                   CLOB;
    SRC_EDGE_COL_NAME_FOR_EACH_EDGE    STRING_LIST_TYPE;
    SRC_VERTEX_COL_NAME_FOR_EACH_EDGE  STRING_LIST_TYPE;
    DEST_EDGE_COL_NAME_FOR_EACH_EDGE   STRING_LIST_TYPE;
    DEST_VERTEX_COL_NAME_FOR_EACH_EDGE STRING_LIST_TYPE;
    EDGE_KEYS_FOR_EACH_EDGE            STRING_LIST_TYPE;
    VERTEX_KEYS_FOR_EACH_VERTEX        STRING_LIST_TYPE;
    ELEMENT_NAME                       VARCHAR2(M_VCSIZ_4K);
    INNER_PROPS_LABELS_STRING          CLOB;
    EDGE_INNER_PROJECTION_STRING       CLOB;
    INNER_QUERY_STRING                 CLOB;
    OUTER_SELECT_STRING                CLOB;
    SRC_OUTER_JOIN_STRING              CLOB;
    DEST_OUTER_JOIN_STRING             CLOB;
    SRC_PROJECTED_COL_ALIAS            VARCHAR2(M_VCSIZ_4K);
    DEST_PROJECTED_COL_ALIAS           VARCHAR2(M_VCSIZ_4K);
  BEGIN
    IF ELEMENT_TYPE = 'EDGE' THEN
      SELECT
        DISTINCT VERTEX_TAB_NAME,
        OBJECT_NAME,
        EDGE_TAB_NAME,
        EDGE_END,
        ELEMENTS.OBJECT_OWNER BULK COLLECT INTO VERTEX_TAB_NAMES,
        VERTEX_OBJECT_NAMES,
        EDGE_TAB_NAMES,
        EDGE_END_LIST,
        VERTEX_OBJECT_OWNERS
      FROM
        SYS.ALL_PG_EDGE_RELATIONSHIPS RELATIONSHIPS
        INNER JOIN SYS.ALL_PG_ELEMENTS ELEMENTS
        ON (RELATIONSHIPS.VERTEX_TAB_NAME = ELEMENTS.ELEMENT_NAME
        AND RELATIONSHIPS.GRAPH_NAME = ELEMENTS.GRAPH_NAME
        AND RELATIONSHIPS.OWNER = ELEMENTS.OWNER)
      WHERE
        RELATIONSHIPS.GRAPH_NAME = GRAPHNAME
        AND ELEMENTS.OWNER = GRAPHOWNER;
 
     FOR IDX1 IN 1..EDGE_TAB_NAMES.COUNT LOOP
        IF EDGE_END_LIST(IDX1) = 'SOURCE' THEN
          SRC_VERTEX_TAB_NAME_TABLE(EDGE_TAB_NAMES(IDX1)) := VERTEX_TAB_NAMES(IDX1);
          SRC_VERTEX_OBJECT_NAME_TABLE(EDGE_TAB_NAMES(IDX1)) := VERTEX_OBJECT_NAMES(IDX1);
          SRC_VERTEX_OBJECT_OWNER_TABLE(EDGE_TAB_NAMES(IDX1)) := VERTEX_OBJECT_OWNERS(IDX1);
        ELSE
          DEST_VERTEX_TAB_NAME_TABLE(EDGE_TAB_NAMES(IDX1)) := VERTEX_TAB_NAMES(IDX1);
          DEST_VERTEX_OBJECT_NAME_TABLE(EDGE_TAB_NAMES(IDX1)) := VERTEX_OBJECT_NAMES(IDX1);
          DEST_VERTEX_OBJECT_OWNER_TABLE(EDGE_TAB_NAMES(IDX1)) := VERTEX_OBJECT_OWNERS(IDX1);
        END IF;
      END LOOP;

      SELECT
        DISTINCT EDGE_COL_NAME,
        VERTEX_COL_NAME,
        EDGE_TAB_NAME BULK COLLECT INTO EDGE_COL_NAME,
        VERTEX_COL_NAME,
        EDGE_TAB_NAMES
      FROM
        SYS.ALL_PG_EDGE_RELATIONSHIPS RELATIONSHIPS
        INNER JOIN SYS.ALL_PG_ELEMENTS ELEMENTS
        ON (RELATIONSHIPS.VERTEX_TAB_NAME = ELEMENTS.ELEMENT_NAME
        AND RELATIONSHIPS.GRAPH_NAME = ELEMENTS.GRAPH_NAME
        AND RELATIONSHIPS.OWNER = ELEMENTS.OWNER)
      WHERE
        RELATIONSHIPS.GRAPH_NAME = GRAPHNAME
        AND ELEMENTS.OWNER = GRAPHOWNER
        AND EDGE_END = 'SOURCE'
      ORDER BY
        EDGE_TAB_NAME;
 
      FOR IDX1 IN 1..EDGE_TAB_NAMES.COUNT LOOP
        IF IDX1 = 1 THEN
          P1 := 1;
          SRC_EDGE_COL_NAME_FOR_EACH_EDGE := NEW STRING_LIST_TYPE();
          SRC_EDGE_COL_NAME_FOR_EACH_EDGE(P1) := EDGE_COL_NAME(IDX1);
          SRC_VERTEX_COL_NAME_FOR_EACH_EDGE := NEW STRING_LIST_TYPE();
          SRC_VERTEX_COL_NAME_FOR_EACH_EDGE(P1) := VERTEX_COL_NAME(IDX1);
          P1 := P1 + 1;
        ELSE
          IF EDGE_TAB_NAMES(IDX1) = EDGE_TAB_NAMES(IDX1 - 1) THEN
            SRC_EDGE_COL_NAME_FOR_EACH_EDGE(P1) := EDGE_COL_NAME(IDX1);
            SRC_VERTEX_COL_NAME_FOR_EACH_EDGE(P1) := VERTEX_COL_NAME(IDX1);
            P1 := P1 + 1;
          ELSE
            SRC_EDGE_COL_NAME_TABLE(EDGE_TAB_NAMES(IDX1 - 1)) := SRC_EDGE_COL_NAME_FOR_EACH_EDGE;
            SRC_VERTEX_COL_NAME_TABLE(EDGE_TAB_NAMES(IDX1 - 1)) := SRC_VERTEX_COL_NAME_FOR_EACH_EDGE;
            P1 := 1;
            SRC_EDGE_COL_NAME_FOR_EACH_EDGE := NEW STRING_LIST_TYPE();
            SRC_EDGE_COL_NAME_FOR_EACH_EDGE(P1) := EDGE_COL_NAME(IDX1);
            SRC_VERTEX_COL_NAME_FOR_EACH_EDGE := NEW STRING_LIST_TYPE();
            SRC_VERTEX_COL_NAME_FOR_EACH_EDGE(P1) := VERTEX_COL_NAME(IDX1);
            P1 := P1 + 1;
          END IF;
        END IF;

        IF IDX1 = EDGE_TAB_NAMES.COUNT THEN
          SRC_EDGE_COL_NAME_TABLE(EDGE_TAB_NAMES(IDX1)) := SRC_EDGE_COL_NAME_FOR_EACH_EDGE;
          SRC_VERTEX_COL_NAME_TABLE(EDGE_TAB_NAMES(IDX1)) := SRC_VERTEX_COL_NAME_FOR_EACH_EDGE;
        END IF;
      END LOOP;
 
      SELECT
        DISTINCT EDGE_COL_NAME,
        VERTEX_COL_NAME,
        EDGE_TAB_NAME BULK COLLECT INTO EDGE_COL_NAME,
        VERTEX_COL_NAME,
        EDGE_TAB_NAMES
      FROM
        SYS.ALL_PG_EDGE_RELATIONSHIPS RELATIONSHIPS
        INNER JOIN SYS.ALL_PG_ELEMENTS ELEMENTS
        ON (RELATIONSHIPS.VERTEX_TAB_NAME = ELEMENTS.ELEMENT_NAME
        AND RELATIONSHIPS.GRAPH_NAME = ELEMENTS.GRAPH_NAME
        AND RELATIONSHIPS.OWNER = ELEMENTS.OWNER)
      WHERE
        RELATIONSHIPS.GRAPH_NAME = GRAPHNAME
        AND ELEMENTS.OWNER = GRAPHOWNER
        AND EDGE_END = 'DESTINATION'
      ORDER BY
        EDGE_TAB_NAME;

      FOR IDX1 IN 1..EDGE_TAB_NAMES.COUNT LOOP
        IF IDX1 = 1 THEN
          P1 := 1;
          DEST_EDGE_COL_NAME_FOR_EACH_EDGE := NEW STRING_LIST_TYPE();
          DEST_EDGE_COL_NAME_FOR_EACH_EDGE(P1) := EDGE_COL_NAME(IDX1);
          DEST_VERTEX_COL_NAME_FOR_EACH_EDGE := NEW STRING_LIST_TYPE();
          DEST_VERTEX_COL_NAME_FOR_EACH_EDGE(P1) := VERTEX_COL_NAME(IDX1);
          P1 := P1 + 1;
        ELSE
          IF EDGE_TAB_NAMES(IDX1) = EDGE_TAB_NAMES(IDX1 - 1) THEN
            DEST_EDGE_COL_NAME_FOR_EACH_EDGE(P1) := EDGE_COL_NAME(IDX1);
            DEST_VERTEX_COL_NAME_FOR_EACH_EDGE(P1) := VERTEX_COL_NAME(IDX1);
            P1 := P1 + 1;
          ELSE
            DEST_EDGE_COL_NAME_TABLE(EDGE_TAB_NAMES(IDX1 - 1)) := DEST_EDGE_COL_NAME_FOR_EACH_EDGE;
            DEST_VERTEX_COL_NAME_TABLE(EDGE_TAB_NAMES(IDX1 - 1)) := DEST_VERTEX_COL_NAME_FOR_EACH_EDGE;
            P1 := 1;
            DEST_EDGE_COL_NAME_FOR_EACH_EDGE := NEW STRING_LIST_TYPE();
            DEST_EDGE_COL_NAME_FOR_EACH_EDGE(P1) := EDGE_COL_NAME(IDX1);
            DEST_VERTEX_COL_NAME_FOR_EACH_EDGE := NEW STRING_LIST_TYPE();
            DEST_VERTEX_COL_NAME_FOR_EACH_EDGE(P1) := VERTEX_COL_NAME(IDX1);
            P1 := P1 + 1;
          END IF;
        END IF;

        IF IDX1 = EDGE_TAB_NAMES.COUNT THEN
          DEST_EDGE_COL_NAME_TABLE(EDGE_TAB_NAMES(IDX1)) := DEST_EDGE_COL_NAME_FOR_EACH_EDGE;
          DEST_VERTEX_COL_NAME_TABLE(EDGE_TAB_NAMES(IDX1)) := DEST_VERTEX_COL_NAME_FOR_EACH_EDGE;
        END IF;
      END LOOP;
      
      SELECT                                                                                                                                                                                                      
          KEYS.ELEMENT_NAME,                                                                                                                                                                                      
          KEYS.COLUMN_NAME                                                                                                                                                                                        
      BULK COLLECT INTO                                                                                                                                                                                           
          VERTEX_ELEMENT_NAMES,                                                                                                                                                                                   
          VERTEX_KEYS                                                                                                                                                                                             
      FROM                                                                                                                                                                                                        
          SYS.ALL_PG_KEYS KEYS                                                                                                                                                                                    
      INNER JOIN                                                                                                                                                                                                  
          SYS.ALL_PG_ELEMENTS ELEMENTS                                                                                                                                                                            
      ON                                                                                                                                                                                                          
          (ELEMENTS.ELEMENT_NAME = KEYS.ELEMENT_NAME                                                                                                                                                              
          AND KEYS.OWNER = ELEMENTS.OWNER                                                                                                                                                                         
          AND KEYS.GRAPH_NAME = ELEMENTS.GRAPH_NAME)                                                                                                                                                              
      LEFT JOIN                                                                                                                                                                                                   
          SYS.ALL_SYNONYMS s                                                                                                                                                                                      
      ON                                                                                                                                                                                                          
          s.SYNONYM_NAME = ELEMENTS.OBJECT_NAME                                                                                                                                                                   
      INNER JOIN                                                                                                                                                                                                  
          SYS.ALL_TAB_COLUMNS c                                                                                                                                                                                   
      ON                                                                                                                                                                                                          
          c.OWNER = COALESCE(s.TABLE_OWNER, ELEMENTS.OBJECT_OWNER)                                                                                                                                 
          AND c.TABLE_NAME = COALESCE(s.TABLE_NAME, ELEMENTS.OBJECT_NAME)                                                                                                                                         
          AND c.COLUMN_NAME = KEYS.COLUMN_NAME                                                                                                                                                                    
      WHERE                                                                                                                                                                                                       
          KEYS.GRAPH_NAME = GRAPHNAME                                                                                                                                                                             
          AND KEYS.OWNER = GRAPHOWNER                                                                                                                                                                             
          AND ELEMENTS.ELEMENT_KIND = 'VERTEX'                                                                                                                                                                    
      ORDER BY                                                                                                                                                                                                    
          KEYS.ELEMENT_NAME,                                                                                                                                                                                      
          c.COLUMN_ID; 
 
      FOR IDX1 IN 1..VERTEX_ELEMENT_NAMES.COUNT LOOP
        IF IDX1 = 1 THEN
          P1 := 1;
          VERTEX_KEYS_FOR_EACH_VERTEX := NEW STRING_LIST_TYPE();
          VERTEX_KEYS_FOR_EACH_VERTEX(P1) := VERTEX_KEYS(IDX1);
          P1 := P1 + 1;
        ELSE
          IF VERTEX_ELEMENT_NAMES(IDX1) = VERTEX_ELEMENT_NAMES(IDX1 - 1) THEN
            VERTEX_KEYS_FOR_EACH_VERTEX(P1) := VERTEX_KEYS(IDX1);
            P1 := P1 + 1;
          ELSE
            VERTEX_KEYS_TABLE(VERTEX_ELEMENT_NAMES(IDX1 - 1)) := VERTEX_KEYS_FOR_EACH_VERTEX;
            P1 := 1;
            VERTEX_KEYS_FOR_EACH_VERTEX := NEW STRING_LIST_TYPE();
            VERTEX_KEYS_FOR_EACH_VERTEX(P1) := VERTEX_KEYS(IDX1);
            P1 := P1 + 1;
          END IF;
        END IF;

        IF IDX1 = VERTEX_ELEMENT_NAMES.COUNT THEN
          VERTEX_KEYS_TABLE(VERTEX_ELEMENT_NAMES(IDX1)) := VERTEX_KEYS_FOR_EACH_VERTEX;
        END IF;
      END LOOP;
 
    END IF;
 
    SELECT
      OBJECT_NAME,
      ELEMENTS.ELEMENT_NAME, 
      ELEM_LABELS.LABEL_NAME,
      LABEL_PROPERTIES.PROPERTY_NAME,
      COLUMN_NAME,
      PROP_DEFINITIONS.COLUMN_EXPR 
      BULK COLLECT INTO OBJECT_NAMES,
      ELEMENTNAMES,
      LABELS,
      PROPERTY_NAMES,
      COLUMN_NAMES,
      COLUMN_EXPRESSIONS
    FROM
      SYS.ALL_PG_ELEMENTS         ELEMENTS
      LEFT JOIN SYS.ALL_PG_ELEMENT_LABELS ELEM_LABELS
      ON (ELEMENTS.ELEMENT_NAME = ELEM_LABELS.ELEMENT_NAME
      AND ELEMENTS.OWNER = ELEM_LABELS.OWNER
      AND ELEMENTS.GRAPH_NAME = ELEM_LABELS.GRAPH_NAME)
      LEFT JOIN SYS.ALL_PG_LABEL_PROPERTIES LABEL_PROPERTIES
      ON (ELEM_LABELS.LABEL_NAME = LABEL_PROPERTIES.LABEL_NAME
      AND ELEM_LABELS.OWNER = LABEL_PROPERTIES.OWNER
      AND ELEM_LABELS.GRAPH_NAME = LABEL_PROPERTIES.GRAPH_NAME)
      LEFT JOIN SYS.ALL_PG_PROP_DEFINITIONS PROP_DEFINITIONS
      ON (PROP_DEFINITIONS.PROPERTY_NAME = LABEL_PROPERTIES.PROPERTY_NAME
      AND PROP_DEFINITIONS.ELEMENT_NAME = ELEMENTS.ELEMENT_NAME
      AND PROP_DEFINITIONS.OWNER = ELEMENTS.OWNER
      AND ELEMENTS.GRAPH_NAME = PROP_DEFINITIONS.GRAPH_NAME)
    WHERE
      ELEMENTS.ELEMENT_KIND = ELEMENT_TYPE
      AND ELEMENTS.GRAPH_NAME = GRAPHNAME
      AND ELEMENTS.OWNER = GRAPHOWNER
    ORDER BY
      OBJECT_NAME,
      ELEMENTS.ELEMENT_NAME,
      ELEM_LABELS.LABEL_NAME,
      LABEL_PROPERTIES.PROPERTY_NAME;

    FOR IDX1 IN 1..OBJECT_NAMES.COUNT LOOP
      IF IDX1 = 1 OR OBJECT_NAMES(IDX1) != OBJECT_NAMES(IDX1 - 1) THEN
        IF IDX1 != 1 THEN
          OBJECT_TO_ELEMENTS(OBJECT_NAMES(IDX1 - 1)) := ELEMENTS_FOR_EACH_OBJECT;
          ELEMENT_TABLE_COLUMN_NAME(ELEMENTNAMES(IDX1 - 1)) := COLUMN_NAMES_FOR_EACH_ELEMENT;
          ELEMENT_TABLE_PROPERTY_NAME(ELEMENTNAMES(IDX1 - 1)) := PROPERTY_NAMES_FOR_EACH_ELEMENT;
          COLUMN_EXPRESSION_LIST(ELEMENTNAMES(IDX1 - 1)) := COLUMN_EXPRESSIONS_FOR_EACH_ELEMENT;
          ELEMENT_TO_LABELS(ELEMENTNAMES(IDX1 - 1)) := LABELS_FOR_EACH_ELEMENT;
        END IF;

        COLUMN_NAMES_FOR_EACH_ELEMENT := NEW STRING_LIST_TYPE();
        PROPERTY_NAMES_FOR_EACH_ELEMENT := NEW STRING_LIST_TYPE();
        PROPERTY_NAMES_FOR_EACH_ELEMENT_INDEXED_BY_STRING.delete;
        LABELS_FOR_EACH_ELEMENT := NEW STRING_LIST_TYPE();
        ELEMENTS_FOR_EACH_OBJECT := NEW STRING_LIST_TYPE();
        COLUMN_EXPRESSIONS_FOR_EACH_ELEMENT := NEW STRING_LIST_TYPE();
        P1 := 1;
        P2 := 1;
        P3 := 1;

        COLUMN_NAMES_FOR_EACH_ELEMENT(P1) := COLUMN_NAMES(IDX1);
        IF PROPERTY_NAMES(IDX1) IS NOT NULL AND NOT PROPERTY_NAMES_FOR_EACH_ELEMENT_INDEXED_BY_STRING.EXISTS(PROPERTY_NAMES(IDX1)) THEN
          PROPERTY_NAMES_FOR_EACH_ELEMENT(P1) := PROPERTY_NAMES(IDX1);
          PROPERTY_NAMES_FOR_EACH_ELEMENT_INDEXED_BY_STRING(PROPERTY_NAMES(IDX1)) := PROPERTY_NAMES(IDX1);
          COLUMN_NAMES_FOR_EACH_ELEMENT(P1) := COLUMN_NAMES(IDX1);
          COLUMN_EXPRESSIONS_FOR_EACH_ELEMENT(P1) := COLUMN_EXPRESSIONS(IDX1);
        END IF;

        ELEMENTS_FOR_EACH_OBJECT(P2) := ELEMENTNAMES(IDX1);
        LABELS_FOR_EACH_ELEMENT(P3) := LABELS(IDX1); 
        P1 := P1 + 1;
        P2 := P2 + 1;
        P3 := P3 + 1;
      ELSIF ELEMENTNAMES(IDX1) = ELEMENTNAMES(IDX1 - 1) THEN

        IF PROPERTY_NAMES(IDX1) IS NOT NULL AND PROPERTY_NAMES(IDX1) != PROPERTY_NAMES(IDX1-1) AND NOT PROPERTY_NAMES_FOR_EACH_ELEMENT_INDEXED_BY_STRING.EXISTS(PROPERTY_NAMES(IDX1)) THEN
          COLUMN_NAMES_FOR_EACH_ELEMENT(P1) := COLUMN_NAMES(IDX1);
          PROPERTY_NAMES_FOR_EACH_ELEMENT(P1) := PROPERTY_NAMES(IDX1);
          PROPERTY_NAMES_FOR_EACH_ELEMENT_INDEXED_BY_STRING(PROPERTY_NAMES(IDX1)) := PROPERTY_NAMES(IDX1);
          COLUMN_EXPRESSIONS_FOR_EACH_ELEMENT(P1) := COLUMN_EXPRESSIONS(IDX1);
          P1 := P1 + 1;
        END IF;
        IF LABELS(IDX1) != LABELS_FOR_EACH_ELEMENT(P3 -1) THEN
          LABELS_FOR_EACH_ELEMENT(P3) := LABELS(IDX1);
          P3 := P3 + 1;
        END IF;
      ELSE        
        ELEMENTS_FOR_EACH_OBJECT(P2) := ELEMENTNAMES(IDX1);
        P2 := P2 + 1;

        ELEMENT_TABLE_COLUMN_NAME(ELEMENTNAMES(IDX1 - 1)) := COLUMN_NAMES_FOR_EACH_ELEMENT;
        ELEMENT_TABLE_PROPERTY_NAME(ELEMENTNAMES(IDX1 - 1)) := PROPERTY_NAMES_FOR_EACH_ELEMENT;
        COLUMN_EXPRESSION_LIST(ELEMENTNAMES(IDX1 - 1)) := COLUMN_EXPRESSIONS_FOR_EACH_ELEMENT;
        ELEMENT_TO_LABELS(ELEMENTNAMES(IDX1 - 1)) := LABELS_FOR_EACH_ELEMENT;
        COLUMN_NAMES_FOR_EACH_ELEMENT := NEW STRING_LIST_TYPE();
        PROPERTY_NAMES_FOR_EACH_ELEMENT := NEW STRING_LIST_TYPE();
        PROPERTY_NAMES_FOR_EACH_ELEMENT_INDEXED_BY_STRING.delete;
        COLUMN_EXPRESSIONS_FOR_EACH_ELEMENT := NEW STRING_LIST_TYPE();
        LABELS_FOR_EACH_ELEMENT := NEW STRING_LIST_TYPE();
        P1 := 1;
        P3 := 1;
        IF  PROPERTY_NAMES(IDX1) IS NOT NULL AND NOT PROPERTY_NAMES_FOR_EACH_ELEMENT_INDEXED_BY_STRING.EXISTS(PROPERTY_NAMES(IDX1)) THEN
          COLUMN_NAMES_FOR_EACH_ELEMENT(P1) := COLUMN_NAMES(IDX1);
          PROPERTY_NAMES_FOR_EACH_ELEMENT(P1) := PROPERTY_NAMES(IDX1);
          PROPERTY_NAMES_FOR_EACH_ELEMENT_INDEXED_BY_STRING(PROPERTY_NAMES(IDX1)) := PROPERTY_NAMES(IDX1);
          COLUMN_EXPRESSIONS_FOR_EACH_ELEMENT(P1) := COLUMN_EXPRESSIONS(IDX1);
        END IF;
        LABELS_FOR_EACH_ELEMENT(P3) := LABELS(IDX1);
        P1 := P1 + 1;
        P3 := P3 + 1;
      END IF;

      IF IDX1 = OBJECT_NAMES.COUNT THEN
        OBJECT_TO_ELEMENTS(OBJECT_NAMES(IDX1)) := ELEMENTS_FOR_EACH_OBJECT;
        ELEMENT_TABLE_COLUMN_NAME(ELEMENTNAMES(IDX1)) := COLUMN_NAMES_FOR_EACH_ELEMENT;
        ELEMENT_TABLE_PROPERTY_NAME(ELEMENTNAMES(IDX1)) := PROPERTY_NAMES_FOR_EACH_ELEMENT;
        COLUMN_EXPRESSION_LIST(ELEMENTNAMES(IDX1)) := COLUMN_EXPRESSIONS_FOR_EACH_ELEMENT;
        ELEMENT_TO_LABELS(ELEMENTNAMES(IDX1)) := LABELS_FOR_EACH_ELEMENT;
      END IF;
    END LOOP;

    SELECT
      ELEMENTS.ELEMENT_NAME,
      KEYS.COLUMN_NAME BULK COLLECT INTO ELEMENTNAMES,
      KEY_LIST
    FROM
      SYS.ALL_PG_KEYS     KEYS
      INNER JOIN SYS.ALL_PG_ELEMENTS ELEMENTS
      ON (ELEMENTS.ELEMENT_NAME = KEYS.ELEMENT_NAME
      AND KEYS.GRAPH_NAME = ELEMENTS.GRAPH_NAME
      AND KEYS.OWNER = ELEMENTS.OWNER)
    WHERE
      ELEMENT_KIND = ELEMENT_TYPE
      AND KEYS.GRAPH_NAME = GRAPHNAME
      AND ELEMENTS.OWNER = GRAPHOWNER
    ORDER BY
      ELEMENTS.ELEMENT_NAME,
      KEYS.COLUMN_NAME;
 
    FOR IDX1 IN 1..ELEMENTNAMES.COUNT LOOP
      IF IDX1 = 1 THEN
        KEY_LIST_FOR_EACH_ELEMENT := NEW STRING_LIST_TYPE();
        P1 := 1;
        KEY_LIST_FOR_EACH_ELEMENT(P1) := KEY_LIST(IDX1);
        P1 := P1 + 1;
      ELSE
        IF ELEMENTNAMES(IDX1) = ELEMENTNAMES(IDX1 - 1) THEN
          KEY_LIST_FOR_EACH_ELEMENT(P1) := KEY_LIST(IDX1);
          P1 := P1 + 1;
        ELSE
          ELEMENT_TO_KEY_LIST_TABLE(ELEMENTNAMES(IDX1 - 1)) := KEY_LIST_FOR_EACH_ELEMENT;
          KEY_LIST_FOR_EACH_ELEMENT := NEW STRING_LIST_TYPE();
          P1 := 1;
          KEY_LIST_FOR_EACH_ELEMENT(P1) := KEY_LIST(IDX1);
          P1 := P1 + 1;
        END IF;
      END IF;

      IF IDX1 = ELEMENTNAMES.COUNT THEN
        ELEMENT_TO_KEY_LIST_TABLE(ELEMENTNAMES(IDX1)) := KEY_LIST_FOR_EACH_ELEMENT;
      END IF;
    END LOOP;

    FOR IDX1 IN 1..DB_TABLE_NAME_LIST.COUNT LOOP
      FOR IDX6 IN 1..OBJECT_TO_ELEMENTS(DB_TABLE_NAME_LIST(IDX1)).COUNT LOOP
        ELEMENT_NAME := OBJECT_TO_ELEMENTS(DB_TABLE_NAME_LIST(IDX1))(IDX6);
        INNER_PROPS_LABELS_STRING := 'JSON_OBJECT(';        
        FOR IDX2 IN 1..DB_TABLE_NAME_LIST.COUNT LOOP
          IF IDX1 = IDX2 THEN
            FOR IDX4 IN 1..ELEMENT_TABLE_PROPERTY_NAME(ELEMENT_NAME).COUNT LOOP
              COLUMN_NAME := ELEMENT_TABLE_COLUMN_NAME(ELEMENT_NAME)(IDX4);
              COLUMN_EXPRESSION := COLUMN_EXPRESSION_LIST(ELEMENT_NAME)(IDX4);

              IF COLUMN_EXPRESSION IS NULL THEN
                INNER_PROPS_LABELS_STRING := INNER_PROPS_LABELS_STRING
                                            || QUOTE_SQL_LITERAL(ELEMENT_TABLE_PROPERTY_NAME(ELEMENT_NAME)(IDX4))
                                            || ' VALUE '
                                            || 'x."'
                                            || COLUMN_NAME
                                            || '"';
                IF (IDX4 = ELEMENT_TABLE_PROPERTY_NAME(ELEMENT_NAME).COUNT) THEN
                  INNER_PROPS_LABELS_STRING := INNER_PROPS_LABELS_STRING
                                              || ' ';
                ELSE
                  INNER_PROPS_LABELS_STRING := INNER_PROPS_LABELS_STRING
                                              || ', ';
                END IF;
              ELSE
                INNER_PROPS_LABELS_STRING := INNER_PROPS_LABELS_STRING
                                            || QUOTE_SQL_LITERAL(ELEMENT_TABLE_PROPERTY_NAME(ELEMENT_NAME)(IDX4))
                                            || ' VALUE '
                                            || COLUMN_EXPRESSION
                                            || '';
                IF (IDX4 != ELEMENT_TABLE_PROPERTY_NAME(ELEMENT_NAME).COUNT) THEN
                  INNER_PROPS_LABELS_STRING := INNER_PROPS_LABELS_STRING
                                              || ', ';
                END IF;
              END IF;
            END LOOP;
          END IF;
        END LOOP;
        
        INNER_PROPS_LABELS_STRING := INNER_PROPS_LABELS_STRING
                                     || ' NULL ON NULL RETURNING JSON) AS properties ';
        
        LABELS_STRING := '';
        FOR IDX4 IN 1..ELEMENT_TO_LABELS(ELEMENT_NAME).COUNT LOOP
          LABELS_STRING := LABELS_STRING
                           || QUOTE_SQL_LITERAL(ELEMENT_TO_LABELS(ELEMENT_NAME)(IDX4));
          IF (IDX4 != ELEMENT_TO_LABELS(ELEMENT_NAME).COUNT) THEN
            LABELS_STRING := LABELS_STRING
                             || ', ';
          END IF;
        END LOOP;
        
        INNER_PROPS_LABELS_STRING := INNER_PROPS_LABELS_STRING
                                     || ', JSON_ARRAY('
                                     || LABELS_STRING
                                     || ' returning JSON) AS labels';
     
        JSON_CONDITION_STRING := '';
        FOR IDX5 IN 1..ELEMENT_TO_KEY_LIST_TABLE(ELEMENT_NAME).COUNT LOOP
          
          
          JSON_CONDITION_STRING := JSON_CONDITION_STRING
                                   || 'X."'
                                   || ELEMENT_TO_KEY_LIST_TABLE(ELEMENT_NAME)(IDX5)
                                   || '"= JSON_QUERY('
                                   || GRAPH_VIZ_TABLE_NAME
                                   || '.'
                                   || VERTEX_ID_COL_NAME
                                   || ', ''$.KEY_VALUE."'
                                   || REPLACE(REPLACE(ELEMENT_TO_KEY_LIST_TABLE(ELEMENT_NAME)(IDX5), '''', ''''''), '\', '\\')
                                   || '"'' RETURNING JSON)';
          IF (IDX5 != ELEMENT_TO_KEY_LIST_TABLE(ELEMENT_NAME).COUNT) THEN
            JSON_CONDITION_STRING := JSON_CONDITION_STRING
                                     || ' AND ';
          END IF;
        END LOOP;
        
        IF ELEMENT_TYPE = 'EDGE' THEN
          EDGE_INNER_PROJECTION_STRING := '';
          FOR IDX4 IN 1..SRC_EDGE_COL_NAME_TABLE(ELEMENT_NAME).COUNT LOOP
            IF SRC_EDGE_COL_NAME_TABLE(ELEMENT_NAME).COUNT = 1 THEN
              SRC_PROJECTED_COL_ALIAS := '__SRC_COL';
            ELSE
              SRC_PROJECTED_COL_ALIAS := '__SRC_COL_' || IDX4;
            END IF;
            EDGE_INNER_PROJECTION_STRING := EDGE_INNER_PROJECTION_STRING
                                            || ', X."'
                                            || SRC_EDGE_COL_NAME_TABLE(ELEMENT_NAME)(IDX4)
                                            || '" AS "'
                                            || SRC_PROJECTED_COL_ALIAS
                                            || '"';
          END LOOP;
          FOR IDX4 IN 1..DEST_EDGE_COL_NAME_TABLE(ELEMENT_NAME).COUNT LOOP
            IF DEST_EDGE_COL_NAME_TABLE(ELEMENT_NAME).COUNT = 1 THEN
              DEST_PROJECTED_COL_ALIAS := '__DST_COL';
            ELSE
              DEST_PROJECTED_COL_ALIAS := '__DST_COL_' || IDX4;
            END IF;
            EDGE_INNER_PROJECTION_STRING := EDGE_INNER_PROJECTION_STRING
                                            || ', X."'
                                            || DEST_EDGE_COL_NAME_TABLE(ELEMENT_NAME)(IDX4)
                                            || '" AS "'
                                            || DEST_PROJECTED_COL_ALIAS
                                            || '"';
          END LOOP;          
          
          INNER_QUERY_STRING := 'SELECT '
                                || INNER_PROPS_LABELS_STRING
                                || EDGE_INNER_PROJECTION_STRING
                                || ' FROM "'
                                || DB_OBJECT_OWNER_LIST(IDX1)
                                || '"."'
                                || DB_TABLE_NAME_LIST(IDX1)
                                || '" X '
                                || 'WHERE JSON_VALUE("'
                                || GRAPH_VIZ_TABLE_NAME
                                || '"."'
                                || VERTEX_ID_COL_NAME
                                || '", ''$.ELEM_TABLE'') = '
                                || QUOTE_SQL_LITERAL(ELEMENT_NAME)
                                || ' AND '
                                || JSON_CONDITION_STRING;

          SRC_JSON_STRING := '';
          FOR IDX2 IN 1..VERTEX_KEYS_TABLE(SRC_VERTEX_TAB_NAME_TABLE(ELEMENT_NAME)).COUNT LOOP
            SRC_JSON_STRING := SRC_JSON_STRING
                               || QUOTE_SQL_LITERAL(VERTEX_KEYS_TABLE(SRC_VERTEX_TAB_NAME_TABLE(ELEMENT_NAME))(IDX2))
                               || ' value src_table."'
                               || VERTEX_KEYS_TABLE(SRC_VERTEX_TAB_NAME_TABLE(ELEMENT_NAME))(IDX2)
                               || '"';
            IF (IDX2 != VERTEX_KEYS_TABLE(SRC_VERTEX_TAB_NAME_TABLE(ELEMENT_NAME)).COUNT) THEN
              SRC_JSON_STRING := SRC_JSON_STRING
                                 || ', ';
            END IF;
          END LOOP;

          DEST_JSON_STRING := '';
          FOR IDX3 IN 1..VERTEX_KEYS_TABLE(DEST_VERTEX_TAB_NAME_TABLE(ELEMENT_NAME)).COUNT LOOP
            DEST_JSON_STRING := DEST_JSON_STRING
                                || QUOTE_SQL_LITERAL(VERTEX_KEYS_TABLE(DEST_VERTEX_TAB_NAME_TABLE(ELEMENT_NAME))(IDX3))
                                || ' value dst_table."'
                                || VERTEX_KEYS_TABLE(DEST_VERTEX_TAB_NAME_TABLE(ELEMENT_NAME))(IDX3)
                                || '"';
            IF (IDX3 != VERTEX_KEYS_TABLE(DEST_VERTEX_TAB_NAME_TABLE(ELEMENT_NAME)).COUNT) THEN
              DEST_JSON_STRING := DEST_JSON_STRING
                                  || ', ';
            END IF;
          END LOOP;
          
          OUTER_SELECT_STRING := 'SELECT p.properties, p.labels, '
                                 || QUOTE_SQL_LITERAL(SRC_VERTEX_TAB_NAME_TABLE(ELEMENT_NAME))
                                 || ' || json_object('
                                 || SRC_JSON_STRING
                                 || ' RETURNING CLOB) as source, '
                                 || QUOTE_SQL_LITERAL(DEST_VERTEX_TAB_NAME_TABLE(ELEMENT_NAME))
                                 || ' || json_object('
                                 || DEST_JSON_STRING
                                 || ' RETURNING CLOB) as target ';
          
          SRC_OUTER_JOIN_STRING := '';
          FOR IDX4 IN 1..SRC_EDGE_COL_NAME_TABLE(ELEMENT_NAME).COUNT LOOP
            IF SRC_EDGE_COL_NAME_TABLE(ELEMENT_NAME).COUNT = 1 THEN
              SRC_PROJECTED_COL_ALIAS := '__SRC_COL';
            ELSE
              SRC_PROJECTED_COL_ALIAS := '__SRC_COL_' || IDX4;
            END IF;
            SRC_OUTER_JOIN_STRING := SRC_OUTER_JOIN_STRING
                                     || 'p."'
                                     || SRC_PROJECTED_COL_ALIAS
                                     || '" = src_table."'
                                     || SRC_VERTEX_COL_NAME_TABLE(ELEMENT_NAME)(IDX4)
                                     || '"';
            IF (IDX4 != SRC_EDGE_COL_NAME_TABLE(ELEMENT_NAME).COUNT) THEN
              SRC_OUTER_JOIN_STRING := SRC_OUTER_JOIN_STRING
                                       || ' AND ';
            END IF;
          END LOOP;
          
          DEST_OUTER_JOIN_STRING := '';
          FOR IDX4 IN 1..DEST_EDGE_COL_NAME_TABLE(ELEMENT_NAME).COUNT LOOP
            IF DEST_EDGE_COL_NAME_TABLE(ELEMENT_NAME).COUNT = 1 THEN
              DEST_PROJECTED_COL_ALIAS := '__DST_COL';
            ELSE
              DEST_PROJECTED_COL_ALIAS := '__DST_COL_' || IDX4;
            END IF;
            DEST_OUTER_JOIN_STRING := DEST_OUTER_JOIN_STRING
                                      || 'p."'
                                      || DEST_PROJECTED_COL_ALIAS
                                      || '" = dst_table."'
                                      || DEST_VERTEX_COL_NAME_TABLE(ELEMENT_NAME)(IDX4)
                                      || '"';
            IF (IDX4 != DEST_EDGE_COL_NAME_TABLE(ELEMENT_NAME).COUNT) THEN
              DEST_OUTER_JOIN_STRING := DEST_OUTER_JOIN_STRING
                                        || ' AND ';
            END IF;
          END LOOP;          
          
          LATERAL_QUERY_STRING := OUTER_SELECT_STRING
                                  || 'FROM ('
                                  || INNER_QUERY_STRING
                                  || ') p '
                                  || 'JOIN "'
                                  || SRC_VERTEX_OBJECT_OWNER_TABLE(ELEMENT_NAME)
                                  || '"."'
                                  || SRC_VERTEX_OBJECT_NAME_TABLE(ELEMENT_NAME)
                                  || '" src_table ON ('
                                  || SRC_OUTER_JOIN_STRING
                                  || ') '
                                  || 'JOIN "'
                                  || DEST_VERTEX_OBJECT_OWNER_TABLE(ELEMENT_NAME)
                                  || '"."'
                                  || DEST_VERTEX_OBJECT_NAME_TABLE(ELEMENT_NAME)
                                  || '" dst_table ON ('
                                  || DEST_OUTER_JOIN_STRING
                                  || ')';
        ELSE                   
          INNER_QUERY_STRING := 'SELECT '
                                || INNER_PROPS_LABELS_STRING
                                || ' FROM "'
                                || DB_OBJECT_OWNER_LIST(IDX1)
                                || '"."'
                                || DB_TABLE_NAME_LIST(IDX1)
                                || '" X '
                                || 'WHERE JSON_VALUE("'
                                || GRAPH_VIZ_TABLE_NAME
                                || '"."'
                                || VERTEX_ID_COL_NAME
                                || '", ''$.ELEM_TABLE'') = '
                                || QUOTE_SQL_LITERAL(ELEMENT_NAME)
                                || ' AND '
                                || JSON_CONDITION_STRING;

          LATERAL_QUERY_STRING := 'SELECT p.properties, p.labels FROM ('
                                  || INNER_QUERY_STRING
                                  || ') p';
        END IF;

        ALL_QUERY_STRING := ALL_QUERY_STRING
                            || LATERAL_QUERY_STRING
                            || ' ';
        IF (IDX1 = DB_TABLE_NAME_LIST.COUNT AND IDX6 = OBJECT_TO_ELEMENTS(DB_TABLE_NAME_LIST(IDX1)).COUNT) THEN
          ALL_QUERY_STRING := ALL_QUERY_STRING
                              || ' ';
        ELSE
          ALL_QUERY_STRING := ALL_QUERY_STRING
                              || 'UNION ALL ';
        END IF;
      END LOOP;
    END LOOP;

    RETURN ALL_QUERY_STRING;
  END PROPERTIES_LATERAL_STRING_AS_CLOB;
 -----------------------------------------------------------------------------
 -- BUILD_JSON - prepare JSON result from vertex_id and edge_id tables
 -----------------------------------------------------------------------------
 FUNCTION BUILD_JSON_USING_JSON_ARRAY(
    VERTEX_TABLE JSON_ARRAY_T,
    EDGE_TABLE JSON_ARRAY_T,
    COUNTER NUMBER,
    GRAPHNAME VARCHAR2,
    GRAPHOWNER VARCHAR2
  ) RETURN CLOB
    ACCESSIBLE BY (FUNCTION ORA_GRAPH_BUILD_JSON_USING_JSON_ARRAY)
    IS
    VERTEX_UNDERLYING_DB_NAME_LIST          SYS.ODCIVARCHAR2LIST;
    VERTEX_DB_TABLE_OBJECT_OWNER            SYS.ODCIVARCHAR2LIST;
    EDGE_UNDERLYING_DB_NAME_LIST            SYS.ODCIVARCHAR2LIST;
    EDGE_DB_TABLE_OBJECT_OWNER              SYS.ODCIVARCHAR2LIST;
    QUERY_STRING                            CLOB;
    LATERALSTRING                           CLOB;
    SUB_QUERY_STRING                        CLOB;
    VERTEX                                  JSON;
    EDGE                                    JSON;
    JSON_FILE                               CLOB;
    DISTINCT_VERTEX_TABLE                   JSON;
    DISTINCT_EDGE_TABLE                     JSON;
    TEMP_JSON                               JSON;
    L_USES_PROPERTY_SENTINEL                BOOLEAN;

    -- Detect the explicit vertex carrier sentinel at array index zero.
    FUNCTION USES_PROPERTY_SENTINEL(
      P_ELEMENTS_JSON JSON
    ) RETURN BOOLEAN IS
      L_IS_CARRIER NUMBER;
    BEGIN
      SELECT
        CASE
          WHEN JSON_EXISTS(P_ELEMENTS_JSON, '$[0]?(@.isPropertyCarrier == true)') THEN 1
          ELSE 0
        END
      INTO
        L_IS_CARRIER
      FROM
        SYS.DUAL;

      RETURN L_IS_CARRIER = 1;
    END USES_PROPERTY_SENTINEL;

  BEGIN
    SELECT
      DISTINCT ELEMENTS.OBJECT_NAME,
      ELEMENTS.OBJECT_OWNER BULK COLLECT INTO VERTEX_UNDERLYING_DB_NAME_LIST,
      VERTEX_DB_TABLE_OBJECT_OWNER
    FROM
      SYS.ALL_PG_ELEMENTS         ELEMENTS
      LEFT JOIN SYS.ALL_PG_ELEMENT_LABELS ELEM_LABELS
      ON (ELEMENTS.ELEMENT_NAME = ELEM_LABELS.ELEMENT_NAME
      AND ELEMENTS.OWNER = ELEM_LABELS.OWNER
      AND ELEMENTS.GRAPH_NAME = ELEM_LABELS.GRAPH_NAME )
      LEFT JOIN SYS.ALL_PG_LABEL_PROPERTIES LABEL_PROPERTIES
      ON (ELEM_LABELS.LABEL_NAME = LABEL_PROPERTIES.LABEL_NAME
      AND ELEM_LABELS.OWNER = LABEL_PROPERTIES.OWNER
      AND ELEM_LABELS.GRAPH_NAME = LABEL_PROPERTIES.GRAPH_NAME)
      LEFT JOIN SYS.ALL_PG_PROP_DEFINITIONS PROP_DEFINITIONS
      ON (PROP_DEFINITIONS.PROPERTY_NAME = LABEL_PROPERTIES.PROPERTY_NAME
      AND PROP_DEFINITIONS.ELEMENT_NAME = ELEMENTS.ELEMENT_NAME
      AND PROP_DEFINITIONS.OWNER = ELEMENTS.OWNER
      AND ELEMENTS.GRAPH_NAME = PROP_DEFINITIONS.GRAPH_NAME)
    WHERE
      ELEMENTS.ELEMENT_KIND = 'VERTEX'
      AND ELEMENTS.GRAPH_NAME = GRAPHNAME
      AND ELEMENTS.OWNER = GRAPHOWNER;

    IF (VERTEX_TABLE.get_Size != 0) THEN
      TEMP_JSON := VERTEX_TABLE.TO_JSON();

      L_USES_PROPERTY_SENTINEL := USES_PROPERTY_SENTINEL(TEMP_JSON);

      IF L_USES_PROPERTY_SENTINEL THEN
        -- Property-carrier input reserves the first array element for a
        -- sentinel; the remaining rows contain extra properties keyed by
        -- the logical vertex ID. Normalize those rows before resolving the
        -- regular graph properties below.
        -- The merge helper rejects name collisions so carrier data cannot
        -- silently overwrite a property defined by the graph schema.
        QUERY_STRING := 'WITH
          FUNCTION MERGE_EXTRA_PROPERTIES(
            P_ELEMENT_ID CLOB,
            P_PROPERTIES JSON,
            P_EXTRA_PROPERTIES JSON
          ) RETURN JSON IS
            L_PROPERTIES_OBJ JSON_OBJECT_T;
            L_EXTRA_PROPERTIES_OBJ JSON_OBJECT_T;
            L_EXTRA_KEYS JSON_KEY_LIST;
          BEGIN
            IF P_EXTRA_PROPERTIES IS NULL THEN
              RETURN P_PROPERTIES;
            END IF;

            IF P_PROPERTIES IS NULL THEN
              L_PROPERTIES_OBJ := JSON_OBJECT_T();
            ELSE
              L_PROPERTIES_OBJ := JSON_OBJECT_T(P_PROPERTIES);
            END IF;

            L_EXTRA_PROPERTIES_OBJ := JSON_OBJECT_T(P_EXTRA_PROPERTIES);
            IF L_EXTRA_PROPERTIES_OBJ IS NULL THEN
              RETURN L_PROPERTIES_OBJ.TO_JSON();
            END IF;

            L_EXTRA_KEYS := L_EXTRA_PROPERTIES_OBJ.GET_KEYS;

            FOR EXTRA_KEY_INDEX IN 1 .. L_EXTRA_KEYS.COUNT LOOP
              IF L_PROPERTIES_OBJ.HAS(L_EXTRA_KEYS(EXTRA_KEY_INDEX)) THEN
                RAISE_APPLICATION_ERROR(-20000, ''Extra property "'' || L_EXTRA_KEYS(EXTRA_KEY_INDEX) || ''" collides with an existing property on element "'' || P_ELEMENT_ID || ''".'');
              END IF;

              L_PROPERTIES_OBJ.PUT(
                L_EXTRA_KEYS(EXTRA_KEY_INDEX),
                L_EXTRA_PROPERTIES_OBJ.GET(L_EXTRA_KEYS(EXTRA_KEY_INDEX))
              );
            END LOOP;

            RETURN L_PROPERTIES_OBJ.TO_JSON();
          END;

        ELEMENT_ROWS AS (
          SELECT
            ELEMENT_ORDINAL AS ELEMENT_ROW_ID,
            ELEMENT_ID_JSON,
            PROPERTY_NAME,
            PROPERTY_VALUE
          FROM
            JSON_TABLE(:1, ''$[*]''
              COLUMNS (
                ELEMENT_ORDINAL FOR ORDINALITY,
                ELEMENT_ID_JSON JSON PATH ''$.id'',
                PROPERTY_NAME VARCHAR2(4000) PATH ''$.propertyName'' NULL ON EMPTY,
                PROPERTY_VALUE JSON PATH ''$.propertyValue'' NULL ON EMPTY
              )
            )
          WHERE
            ELEMENT_ORDINAL > 1
        ),
        RANKED_EXTRA_PROPS AS (
          SELECT
            ELEMENT_ID_JSON,
            PROPERTY_NAME,
            PROPERTY_VALUE,
            ROW_NUMBER() OVER (PARTITION BY ELEMENT_ID_JSON, PROPERTY_NAME ORDER BY ELEMENT_ROW_ID) AS PROPERTY_RN
          FROM
            ELEMENT_ROWS
          WHERE
            PROPERTY_NAME IS NOT NULL
        ),
        DEDUPED_EXTRA_PROPS AS (
          SELECT
            ELEMENT_ID_JSON,
            PROPERTY_NAME,
            PROPERTY_VALUE
          FROM
            RANKED_EXTRA_PROPS
          WHERE
            PROPERTY_RN = 1
        ),
        EXTRA_PROPERTIES_BY_ELEMENT AS (
          SELECT
            ELEMENT_ID_JSON,
            JSON_OBJECTAGG(PROPERTY_NAME VALUE PROPERTY_VALUE FORMAT JSON NULL ON NULL RETURNING JSON) AS EXTRA_PROPERTIES
          FROM
            DEDUPED_EXTRA_PROPS
          GROUP BY
            ELEMENT_ID_JSON
        ),
        ELEMENTS_WITH_EXTRAS AS (
          SELECT
            JSON_VALUE(DISTINCT_ELEMENTS.ELEMENT_ID_JSON, ''$.ELEM_TABLE'') ||
              JSON_QUERY(DISTINCT_ELEMENTS.ELEMENT_ID_JSON, ''$.KEY_VALUE'' RETURNING CLOB) AS ELEMENT_ID_KEY,
            DISTINCT_ELEMENTS.ELEMENT_ID_JSON,
            EXTRA_PROPERTIES_BY_ELEMENT.EXTRA_PROPERTIES
          FROM
            (
              SELECT
                ELEMENT_ID_JSON
              FROM
                (
                  SELECT
                    ELEMENT_ID_JSON,
                    ROW_NUMBER() OVER (PARTITION BY ELEMENT_ID_JSON ORDER BY ELEMENT_ROW_ID) AS ELEMENT_RN
                  FROM
                    ELEMENT_ROWS
                )
              WHERE
                ELEMENT_RN = 1
            ) DISTINCT_ELEMENTS
            LEFT JOIN EXTRA_PROPERTIES_BY_ELEMENT
            ON EXTRA_PROPERTIES_BY_ELEMENT.ELEMENT_ID_JSON = DISTINCT_ELEMENTS.ELEMENT_ID_JSON
        ),
        VERTICES AS (';

        -- Resolve graph-defined properties from the canonical ID JSON while
        -- retaining the extra properties collected from the carrier rows.
        LATERALSTRING := DBMS_GVT.PROPERTIES_LATERAL_STRING_AS_CLOB(VERTEX_UNDERLYING_DB_NAME_LIST, VERTEX_DB_TABLE_OBJECT_OWNER, 'EWE', 'ELEMENT_ID_JSON', GRAPHNAME, GRAPHOWNER, 'VERTEX');

        SUB_QUERY_STRING := '
          SELECT
            JSON_OBJECT (''id'' VALUE EWE.ELEMENT_ID_KEY,
            ''original_id'' VALUE EWE.ELEMENT_ID_JSON,
            ''properties'' VALUE CASE
              WHEN EWE.EXTRA_PROPERTIES IS NULL THEN PROPERTIES_TABLE.PROPERTIES
              ELSE MERGE_EXTRA_PROPERTIES(
                EWE.ELEMENT_ID_KEY,
                PROPERTIES_TABLE.PROPERTIES,
                EWE.EXTRA_PROPERTIES
              )
            END,
            ''labels'' VALUE PROPERTIES_TABLE.LABELS ABSENT ON NULL RETURNING JSON) AS VERTEX
          FROM
            ELEMENTS_WITH_EXTRAS EWE,
            LATERAL('
                          || LATERALSTRING
                          || ') PROPERTIES_TABLE ';
        QUERY_STRING := QUERY_STRING
                        || SUB_QUERY_STRING;
        QUERY_STRING := QUERY_STRING
                        || '
        )
        SELECT
          COALESCE(JSON_ARRAYAGG(VERTEX RETURNING JSON), JSON_ARRAY(RETURNING JSON))
        FROM
          VERTICES';

        EXECUTE IMMEDIATE QUERY_STRING INTO VERTEX USING TEMP_JSON;
      ELSE
        -- Preserve the existing path for ordinary vertex-ID input, which has
        -- no sentinel and therefore contains only rows to resolve.
        SELECT
          JSON_ARRAYAGG(V_ID RETURNING JSON)
        INTO
          DISTINCT_VERTEX_TABLE
        FROM
          (
            SELECT DISTINCT
              V_ID
            FROM
              JSON_TABLE ( TEMP_JSON, '$[*]'
                COLUMNS (
                    V_ID JSON PATH '$'
                )
              )
          );

        QUERY_STRING := 'WITH VERTICES AS (';

        LATERALSTRING := DBMS_GVT.PROPERTIES_LATERAL_STRING_AS_CLOB(VERTEX_UNDERLYING_DB_NAME_LIST, VERTEX_DB_TABLE_OBJECT_OWNER, 'VT', 'V_ID', GRAPHNAME, GRAPHOWNER, 'VERTEX');

        SUB_QUERY_STRING := '
            SELECT
              JSON_OBJECT (''id'' VALUE JSON_VALUE(VT.V_ID,
              ''$.ELEM_TABLE'') || JSON_QUERY(VT.V_ID,
              ''$.KEY_VALUE'' RETURNING CLOB),
              ''original_id'' VALUE VT.V_ID,
              ''properties'' VALUE PROPERTIES_TABLE.PROPERTIES,
              ''labels'' VALUE PROPERTIES_TABLE.LABELS ABSENT ON NULL RETURNING JSON) AS VERTEX
            FROM
              JSON_TABLE(:1  , ''$[*]'' COLUMNS(V_ID json path ''$'')) AS VT,
              LATERAL('
                            || LATERALSTRING
                            || ') PROPERTIES_TABLE ';
        QUERY_STRING := QUERY_STRING
                        || SUB_QUERY_STRING;
        QUERY_STRING := QUERY_STRING
                        || '
          )
          SELECT
          JSON_ARRAYAGG(VERTEX RETURNING JSON)
          FROM
            VERTICES';
        EXECUTE IMMEDIATE QUERY_STRING INTO VERTEX USING DISTINCT_VERTEX_TABLE;
      END IF;
    ELSE

      SELECT
        JSON_ARRAY() INTO VERTEX;
    END IF;

    SELECT
      DISTINCT ELEMENTS.OBJECT_NAME,
      ELEMENTS.OBJECT_OWNER BULK COLLECT INTO EDGE_UNDERLYING_DB_NAME_LIST,
      EDGE_DB_TABLE_OBJECT_OWNER
    FROM
      SYS.ALL_PG_ELEMENTS       ELEMENTS
      INNER JOIN SYS.ALL_PG_ELEMENT_LABELS ELEMENTS_LABELS
      ON (ELEMENTS.ELEMENT_NAME = ELEMENTS_LABELS.ELEMENT_NAME
      AND ELEMENTS.GRAPH_NAME = ELEMENTS_LABELS.GRAPH_NAME
      AND ELEMENTS.OWNER = ELEMENTS_LABELS.OWNER)
    WHERE
      ELEMENTS.ELEMENT_KIND = 'EDGE'
      AND ELEMENTS.GRAPH_NAME = GRAPHNAME
      AND ELEMENTS.OWNER = GRAPHOWNER;

    IF (EDGE_TABLE.get_Size != 0) THEN
      TEMP_JSON := EDGE_TABLE.TO_JSON();

      SELECT
        JSON_ARRAYAGG(E_ID RETURNING JSON)
      INTO
        DISTINCT_EDGE_TABLE
      FROM
        (
          SELECT DISTINCT
            E_ID
          FROM
            JSON_TABLE ( TEMP_JSON, '$[*]'
              COLUMNS (
                  E_ID JSON PATH '$'
              )
            )
        );

        QUERY_STRING := 'WITH EDGES AS (
              SELECT
                JSON_OBJECT(''id'' VALUE JSON_VALUE(ET.E_ID,
                ''$.ELEM_TABLE'') || JSON_QUERY(ET.E_ID,
                ''$.KEY_VALUE'' RETURNING CLOB),
                ''original_id'' VALUE ET.E_ID,
                ''source'' value PROPERTIES_TABLE.SOURCE,
                ''target'' value PROPERTIES_TABLE.TARGET,
                ''properties'' VALUE PROPERTIES_TABLE.PROPERTIES,
                ''labels'' VALUE PROPERTIES_TABLE.LABELS ABSENT ON NULL RETURNING JSON ) AS EDGE
              FROM
                JSON_TABLE(:1  , ''$[*]'' COLUMNS(E_ID json path ''$'')) AS ET,
                LATERAL(';

        LATERALSTRING := DBMS_GVT.PROPERTIES_LATERAL_STRING_AS_CLOB(EDGE_UNDERLYING_DB_NAME_LIST, EDGE_DB_TABLE_OBJECT_OWNER, 'ET', 'E_ID', GRAPHNAME, GRAPHOWNER, 'EDGE');

        QUERY_STRING := QUERY_STRING
                        || LATERALSTRING;
        QUERY_STRING := QUERY_STRING
                        || ') PROPERTIES_TABLE) SELECT JSON_ARRAYAGG(EDGE RETURNING JSON) FROM EDGES';
        EXECUTE IMMEDIATE QUERY_STRING INTO EDGE USING DISTINCT_EDGE_TABLE;
    ELSE
      SELECT
        JSON_ARRAY() INTO EDGE;
    END IF;

    SELECT
      JSON_OBJECT('vertices' VALUE VERTEX,
      'edges' VALUE EDGE,
      'numResults' VALUE COUNTER,
      'graphOwner' VALUE GRAPHOWNER,
      'graphName' VALUE GRAPHNAME RETURNING CLOB) INTO JSON_FILE
    FROM
      SYS.DUAL;
    RETURN JSON_FILE;
  END BUILD_JSON_USING_JSON_ARRAY;
END DBMS_GVT;
/

CREATE OR REPLACE FUNCTION ORA_GRAPH_BUILD_JSON_USING_JSON_ARRAY(
   VERTEX_TABLE JSON_ARRAY_T,
   EDGE_TABLE JSON_ARRAY_T,
   COUNTER NUMBER,
   GRAPHNAME VARCHAR2,
   GRAPHOWNER VARCHAR2
 ) RETURN CLOB IS
 BEGIN
   RETURN DBMS_GVT.BUILD_JSON_USING_JSON_ARRAY(VERTEX_TABLE, EDGE_TABLE, COUNTER, GRAPHNAME, GRAPHOWNER);
 END ORA_GRAPH_BUILD_JSON_USING_JSON_ARRAY;
 /
/*
APEX can render JSON in the format {"vertices" : [...], "edges":[...]}
In this function, we build two query strings, one for vertex and one for edge.
After we have query strings, we use dynamic sql to execute the quries and 
put the result in required json format.
*/
CREATE OR REPLACE FUNCTION ORA_SQLGRAPH_TO_JSON (
  CURS_ID INTEGER,
  PAGE_START NUMBER DEFAULT 0,
  PAGE_SIZE NUMBER DEFAULT NULL
) RETURN CLOB
  AUTHID CURRENT_USER IS
  M_VCSIZ_4K                              CONSTANT PLS_INTEGER := 4000;
  JSON_FILE                               CLOB; --the returned result
  GRAPHNAME                               VARCHAR2(M_VCSIZ_4K);
  ELEMENT_NAME                            VARCHAR2(M_VCSIZ_4K);
  GRAPHOWNER                              VARCHAR2(M_VCSIZ_4K);
  -- Define a type for caching element information
  TYPE ELEMENT_REC IS RECORD (
    ELEMENT_NAME VARCHAR2(M_VCSIZ_4K),
    ELEMENT_KIND VARCHAR2(M_VCSIZ_4K)
  );
  TYPE ELEMENT_TAB IS TABLE OF ELEMENT_REC;
  ELEMENT_CACHE                           ELEMENT_TAB := ELEMENT_TAB();
  L_COLS                                  INTEGER;
  TAB_REC                                 SYS.DBMS_SQL.DESC_TAB2;
  CUR                                     SYS_REFCURSOR;
  L_FLAG                                  NUMBER;
  L_JSON                                  JSON;
  TYPE JSON_ARRAY_TAB IS TABLE OF JSON_ARRAY_T INDEX BY PLS_INTEGER;
  TYPE ELEMENT_KIND_BY_COLUMN_TAB IS TABLE OF VARCHAR2(M_VCSIZ_4K) INDEX BY PLS_INTEGER;
  COLUMN_VALUES                           JSON_ARRAY_TAB;
  ELEMENT_KIND_BY_COLUMN                  ELEMENT_KIND_BY_COLUMN_TAB;
  P1                                      NUMBER := 0; -- rows rendered
  VERTEX_TABLE                            JSON_ARRAY_T := JSON_ARRAY_T();
  EDGE_TABLE                              JSON_ARRAY_T := JSON_ARRAY_T();
  VERTEX_COL_NAMES                        JSON_ARRAY_T := JSON_ARRAY_T();
  EDGE_COL_NAMES                          JSON_ARRAY_T := JSON_ARRAY_T();
  L_HAVING_ELEMENT_ID                     BOOLEAN := FALSE;
  COUNTER                                 NUMBER := 0; -- rows fetched
  L_JSON_OBJ                              JSON_OBJECT_T;
  isLastResultSet                         BOOLEAN := FALSE;
  FETCH_ROWS_INTEGER                      INTEGER;
  L_RENDER_ROW                            BOOLEAN;
  MULTI_GRAPH_ERROR_MESSAGE               CONSTANT VARCHAR2(M_VCSIZ_4K) := 'ora_sqlgraph_to_json only supports queries from a single graph. Please adjust the query accordingly.';

BEGIN
  SYS.DBMS_SQL.DESCRIBE_COLUMNS2(
    C => CURS_ID,
    COL_CNT => L_COLS,
    DESC_T => TAB_REC
  );

  FOR POS IN 1 .. L_COLS LOOP
    CASE TAB_REC (POS).COL_TYPE
      WHEN 119 THEN
        SYS.DBMS_SQL.DEFINE_COLUMN (CURS_ID, POS, L_JSON);
        COLUMN_VALUES(POS) := JSON_ARRAY_T();
      ELSE
        NULL;
    END CASE;
  END LOOP;

  LOOP
    FETCH_ROWS_INTEGER := SYS.DBMS_SQL.FETCH_ROWS(CURS_ID);
    IF FETCH_ROWS_INTEGER > 0 THEN
      COUNTER := COUNTER + 1;

      IF (PAGE_START < 0
      OR PAGE_SIZE <= 0) THEN
        RAISE_APPLICATION_ERROR(-20000, 'Please provide valid values for page_start and page_size parameter. page_start should be an integer equal to or greater than 0. page_size should be an integer greater than 0.');
      END IF;

      L_RENDER_ROW := ((COUNTER > PAGE_START
      AND COUNTER <= PAGE_START + PAGE_SIZE)
      OR (PAGE_SIZE IS NULL));

      FOR POS IN 1 .. L_COLS LOOP
        IF TAB_REC(POS).COL_TYPE = 119 THEN
          SYS.DBMS_SQL.COLUMN_VALUE (CURS_ID, POS, L_JSON);
          IF L_RENDER_ROW THEN
            COLUMN_VALUES(POS).APPEND(L_JSON);
          END IF;
          IF L_JSON IS NOT NULL
          AND JSON_EXISTS(L_JSON, '$.ELEM_TABLE')
          AND JSON_EXISTS(L_JSON, '$.GRAPH_OWNER')
          AND JSON_EXISTS(L_JSON, '$.GRAPH_NAME')
          AND JSON_EXISTS(L_JSON, '$.KEY_VALUE') THEN
            L_HAVING_ELEMENT_ID := TRUE;
            IF GRAPHNAME IS NULL AND GRAPHOWNER IS NULL THEN
              GRAPHNAME := JSON_VALUE(L_JSON, '$.GRAPH_NAME');
              GRAPHOWNER := JSON_VALUE(L_JSON, '$.GRAPH_OWNER');
              SELECT
                ELEMENT_NAME,
                ELEMENT_KIND
              BULK COLLECT INTO ELEMENT_CACHE
              FROM
                SYS.ALL_PG_ELEMENTS
              WHERE
                GRAPH_NAME = GRAPHNAME
                AND OWNER = GRAPHOWNER;
            ELSIF GRAPHNAME != JSON_VALUE(L_JSON, '$.GRAPH_NAME')
              OR GRAPHOWNER != JSON_VALUE(L_JSON, '$.GRAPH_OWNER') THEN
              RAISE_APPLICATION_ERROR(-20000, MULTI_GRAPH_ERROR_MESSAGE);
            END IF;

            ELEMENT_NAME := NULL;
            FOR I IN 1 .. ELEMENT_CACHE.COUNT LOOP
              IF ELEMENT_CACHE(I).ELEMENT_NAME = JSON_VALUE(L_JSON, '$.ELEM_TABLE') THEN
                ELEMENT_NAME := ELEMENT_CACHE(I).ELEMENT_KIND;
                EXIT;
              END IF;
            END LOOP;
            IF ELEMENT_NAME IS NULL THEN
              RAISE_APPLICATION_ERROR(-20000, 'Element ' || JSON_VALUE(L_JSON, '$.ELEM_TABLE') || ' not found in graph ' || GRAPHNAME);
            END IF;
            ELEMENT_KIND_BY_COLUMN(POS) := ELEMENT_NAME;
          END IF;
        END IF;
      END LOOP;

      IF L_RENDER_ROW THEN
        P1 := P1 + 1;
        IF (
          PAGE_SIZE IS NOT NULL
          AND P1 = PAGE_SIZE
        ) THEN
          EXIT;
        END IF;
      END IF;
    ELSIF FETCH_ROWS_INTEGER = 0 THEN
      isLastResultSet := TRUE;
      EXIT;
    END IF;
  END LOOP;

  IF COUNTER < PAGE_START THEN
    RAISE_APPLICATION_ERROR(-20000, 'page_start index exceeds the total number of rows returned. Please reset page_start to a valid value within the range of available results.');
  END IF;

  FOR POS IN 1 .. L_COLS LOOP
    IF ELEMENT_KIND_BY_COLUMN.EXISTS(POS) THEN
      IF ELEMENT_KIND_BY_COLUMN(POS) = 'VERTEX' THEN
        VERTEX_COL_NAMES.APPEND(TAB_REC(POS).COL_NAME);
      ELSE
        EDGE_COL_NAMES.APPEND(TAB_REC(POS).COL_NAME);
      END IF;
    END IF;
  END LOOP;

  IF P1 > 0 THEN
    FOR ROW_INDEX IN 0 .. P1 - 1 LOOP
      FOR POS IN 1 .. L_COLS LOOP
        IF ELEMENT_KIND_BY_COLUMN.EXISTS(POS) THEN
          IF ELEMENT_KIND_BY_COLUMN(POS) = 'VERTEX' THEN
            VERTEX_TABLE.APPEND(COLUMN_VALUES(POS).GET(ROW_INDEX));
          ELSE
            EDGE_TABLE.APPEND(COLUMN_VALUES(POS).GET(ROW_INDEX));
          END IF;
        END IF;
      END LOOP;
    END LOOP;
  END IF;

  IF NOT L_HAVING_ELEMENT_ID AND COUNTER != 0 THEN
    IF COUNTER > PAGE_START THEN
      RAISE_APPLICATION_ERROR(-20000, 'Please add vertex_id/edge_id to the COLUMNS clause and project the corresponding column name in the SELECT clause.');
    END IF;
  END IF;
    JSON_FILE := ORA_GRAPH_BUILD_JSON_USING_JSON_ARRAY(VERTEX_TABLE, EDGE_TABLE, P1, GRAPHNAME, GRAPHOWNER);
    L_JSON_OBJ := JSON_OBJECT_T(JSON_FILE);
    L_JSON_OBJ.PUT('vertexIdColumnNames', VERTEX_COL_NAMES);
    L_JSON_OBJ.PUT('edgeIdColumnNames', EDGE_COL_NAMES);
    IF isLastResultSet OR PAGE_SIZE IS NULL THEN
      L_JSON_OBJ.PUT('isLastResultSet', TRUE);
    ELSE
      IF P1 < PAGE_SIZE THEN
        L_JSON_OBJ.PUT('isLastResultSet', TRUE);
      ELSE
        L_JSON_OBJ.PUT('isLastResultSet', FALSE);
      END IF;
    END IF;

  RETURN L_JSON_OBJ.TO_CLOB();
END ORA_SQLGRAPH_TO_JSON;
/

CREATE OR REPLACE FUNCTION ORA_SQLGRAPH_JSON_GVT_CONFIG (
  CURS_ID INTEGER,
  GVT_CONFIG JSON,
  PAGE_START NUMBER DEFAULT 0,
  PAGE_SIZE NUMBER DEFAULT NULL
) RETURN CLOB
  AUTHID CURRENT_USER IS
  -- Render one page of an open DBMS_SQL cursor using the validated gvt_config.
  -- Cursor metadata remains authoritative for column order and data types;
  -- query text is not reparsed here.
  M_VCSIZ_4K                              CONSTANT PLS_INTEGER := 4000;
  NUMBER_TYPE_CODE                        CONSTANT PLS_INTEGER := 2;
  BINARY_DOUBLE_TYPE_CODE                 CONSTANT PLS_INTEGER := 101;
  JSON_TYPE_CODE                          CONSTANT PLS_INTEGER := 119;
  JSON_FILE                               CLOB; --the returned result
  GRAPHNAME                               VARCHAR2(M_VCSIZ_4K);
  GRAPHOWNER                              VARCHAR2(M_VCSIZ_4K);
  -- Cache graph element names and kinds after the first element ID establishes
  -- the graph owner and graph name.
  TYPE ELEMENT_REC IS RECORD (
    ELEMENT_NAME VARCHAR2(M_VCSIZ_4K),
    ELEMENT_KIND VARCHAR2(M_VCSIZ_4K)
  );
  TYPE ELEMENT_TAB IS TABLE OF ELEMENT_REC;
  ELEMENT_CACHE                           ELEMENT_TAB := ELEMENT_TAB();
  TYPE BOOLEAN_BY_POSITION_TAB IS TABLE OF BOOLEAN INDEX BY PLS_INTEGER;
  TYPE VARCHAR_BY_POSITION_TAB IS TABLE OF VARCHAR2(M_VCSIZ_4K) INDEX BY PLS_INTEGER;
  TYPE EXTRA_PROPERTY_REC IS RECORD (
    TARGET_POS PLS_INTEGER,
    SOURCE_POS PLS_INTEGER,
    TARGET_KIND VARCHAR2(16)
  );
  TYPE EXTRA_PROPERTY_TAB IS TABLE OF EXTRA_PROPERTY_REC INDEX BY PLS_INTEGER;
  L_COLS                                  INTEGER;
  TAB_REC                                 SYS.DBMS_SQL.DESC_TAB2;
  L_JSON                                  JSON;
  L_NUMBER_VALUE                          NUMBER;
  L_BINARY_DOUBLE_VALUE                   BINARY_DOUBLE;
  SUPPORTED_COLUMN                        BOOLEAN_BY_POSITION_TAB;
  ELEMENT_ID_COLUMN_KIND                  VARCHAR_BY_POSITION_TAB;
  CONFIGURED_TARGET                       BOOLEAN_BY_POSITION_TAB;
  EXTRA_PROPERTY_MAPPINGS                 EXTRA_PROPERTY_TAB;
  EXTRA_PROPERTY_COUNT                    PLS_INTEGER := 0;
  EXTRA_TARGETS_VALIDATED                 BOOLEAN := FALSE;
  VERTEX_HAS_CONFIGURED_PROPERTIES        BOOLEAN := FALSE;
  PROPERTY_NAME                           VARCHAR2(M_VCSIZ_4K);
  VERTEX_ID_COLUMN_LIST                   SYS.ODCINUMBERLIST := SYS.ODCINUMBERLIST();
  EDGE_ID_COLUMN_LIST                     SYS.ODCINUMBERLIST := SYS.ODCINUMBERLIST();
  P1                                      NUMBER := 0; -- rows rendered
  V1                                      NUMBER := 1;
  E1                                      NUMBER := 1;
  VERTEX_TABLE                            JSON_ARRAY_T := JSON_ARRAY_T();
  EDGE_TABLE                              JSON_ARRAY_T := JSON_ARRAY_T();
  VERTEX_COL_NAMES                        JSON_ARRAY_T := JSON_ARRAY_T();
  EDGE_COL_NAMES                          JSON_ARRAY_T := JSON_ARRAY_T();
  L_HAVING_ELEMENT_ID                     BOOLEAN := FALSE;
  COUNTER                                 NUMBER := 0; -- rows fetched
  L_JSON_OBJ                              JSON_OBJECT_T;
  isLastResultSet                         BOOLEAN := FALSE;
  FETCH_ROWS_INTEGER                      INTEGER;
  L_RENDER_ROW                            BOOLEAN;
  MULTI_GRAPH_ERROR_MESSAGE               CONSTANT VARCHAR2(M_VCSIZ_4K) := 'ora_sqlgraph_to_json only supports queries from a single graph. Please adjust the query accordingly.';

  -- Define JSON element ids and numeric algorithm output columns.
  PROCEDURE DEFINE_RESULT_COLUMN(POS PLS_INTEGER) IS
  BEGIN
    SUPPORTED_COLUMN(POS) := FALSE;

    CASE TAB_REC(POS).COL_TYPE
      WHEN NUMBER_TYPE_CODE THEN
        SYS.DBMS_SQL.DEFINE_COLUMN(CURS_ID, POS, L_NUMBER_VALUE);
        SUPPORTED_COLUMN(POS) := TRUE;
      WHEN BINARY_DOUBLE_TYPE_CODE THEN
        SYS.DBMS_SQL.DEFINE_COLUMN(CURS_ID, POS, L_BINARY_DOUBLE_VALUE);
        SUPPORTED_COLUMN(POS) := TRUE;
      WHEN JSON_TYPE_CODE THEN
        SYS.DBMS_SQL.DEFINE_COLUMN(CURS_ID, POS, L_JSON);
      ELSE
        NULL;
    END CASE;
  END DEFINE_RESULT_COLUMN;

  -- Report whether a projected column can be used as a numeric algorithm output value.
  FUNCTION IS_SUPPORTED_COLUMN(POS PLS_INTEGER) RETURN BOOLEAN IS
  BEGIN
    RETURN SUPPORTED_COLUMN.EXISTS(POS) AND SUPPORTED_COLUMN(POS);
  END IS_SUPPORTED_COLUMN;

  -- Keep data-type errors readable without duplicating DBMS_SQL type-code
  -- formatting at every validation site.
  FUNCTION COLUMN_TYPE_DETAIL(POS PLS_INTEGER) RETURN VARCHAR2 IS
  BEGIN
    RETURN 'DBMS_SQL type code ' || TAB_REC(POS).COL_TYPE;
  END COLUMN_TYPE_DETAIL;

  -- Detect native SQL/JSON element-id payloads emitted by vertex_id and edge_id projections.
  FUNCTION IS_ELEMENT_ID_JSON(P_JSON JSON) RETURN BOOLEAN IS
    L_IS_ELEMENT_ID NUMBER;
  BEGIN
    SELECT
      CASE
        WHEN JSON_EXISTS(P_JSON, '$.ELEM_TABLE')
          AND JSON_EXISTS(P_JSON, '$.GRAPH_OWNER')
          AND JSON_EXISTS(P_JSON, '$.GRAPH_NAME')
          AND JSON_EXISTS(P_JSON, '$.KEY_VALUE')
        THEN 1
        ELSE 0
      END
    INTO
      L_IS_ELEMENT_ID
    FROM
      SYS.DUAL;

    RETURN L_IS_ELEMENT_ID = 1;
  END IS_ELEMENT_ID_JSON;

  -- Capture the graph identity from the first element id and reject rows from any other graph.
  PROCEDURE ENSURE_SINGLE_GRAPH(P_JSON JSON) IS
    L_GRAPHNAME VARCHAR2(M_VCSIZ_4K);
    L_GRAPHOWNER VARCHAR2(M_VCSIZ_4K);
  BEGIN
    SELECT
      JSON_VALUE(P_JSON, '$.GRAPH_NAME'),
      JSON_VALUE(P_JSON, '$.GRAPH_OWNER')
    INTO
      L_GRAPHNAME,
      L_GRAPHOWNER
    FROM
      SYS.DUAL;

    IF GRAPHNAME IS NULL AND GRAPHOWNER IS NULL THEN
      GRAPHNAME := L_GRAPHNAME;
      GRAPHOWNER := L_GRAPHOWNER;

      -- Populate the cache with all elements for this graph and owner.
      SELECT
        ELEMENT_NAME,
        ELEMENT_KIND
      BULK COLLECT INTO ELEMENT_CACHE
      FROM
        SYS.ALL_PG_ELEMENTS
      WHERE
        GRAPH_NAME = GRAPHNAME
        AND OWNER = GRAPHOWNER;
    ELSIF GRAPHNAME != L_GRAPHNAME OR GRAPHOWNER != L_GRAPHOWNER THEN
      RAISE_APPLICATION_ERROR(-20000, MULTI_GRAPH_ERROR_MESSAGE);
    END IF;
  END ENSURE_SINGLE_GRAPH;

  -- Look up whether an element-id JSON value belongs to a vertex element or edge element.
  FUNCTION ELEMENT_KIND_FOR_JSON(P_JSON JSON) RETURN VARCHAR2 IS
    L_ELEMENT_TABLE VARCHAR2(M_VCSIZ_4K);
    L_ELEMENT_KIND VARCHAR2(M_VCSIZ_4K);
  BEGIN
    SELECT
      JSON_VALUE(P_JSON, '$.ELEM_TABLE')
    INTO
      L_ELEMENT_TABLE
    FROM
      SYS.DUAL;

    L_ELEMENT_KIND := NULL;
    FOR I IN 1 .. ELEMENT_CACHE.COUNT LOOP
      IF ELEMENT_CACHE(I).ELEMENT_NAME = L_ELEMENT_TABLE THEN
        L_ELEMENT_KIND := ELEMENT_CACHE(I).ELEMENT_KIND;
        EXIT;
      END IF;
    END LOOP;

    IF L_ELEMENT_KIND IS NULL THEN
      RAISE_APPLICATION_ERROR(-20000, 'Element ' || L_ELEMENT_TABLE || ' not found in graph ' || GRAPHNAME);
    END IF;

    RETURN L_ELEMENT_KIND;
  END ELEMENT_KIND_FOR_JSON;

  -- Read the current row's numeric algorithm output value into a JSON object.
  PROCEDURE PUT_NUMERIC_COLUMN_VALUE_AS_JSON(
    P_OBJECT IN OUT JSON_OBJECT_T,
    P_KEY VARCHAR2,
    POS PLS_INTEGER
  ) IS
  BEGIN
    CASE TAB_REC(POS).COL_TYPE
      WHEN NUMBER_TYPE_CODE THEN
        SYS.DBMS_SQL.COLUMN_VALUE(CURS_ID, POS, L_NUMBER_VALUE);
        IF L_NUMBER_VALUE IS NULL THEN
          P_OBJECT.PUT_NULL(P_KEY);
        ELSE
          P_OBJECT.PUT(P_KEY, L_NUMBER_VALUE);
        END IF;
      WHEN BINARY_DOUBLE_TYPE_CODE THEN
        SYS.DBMS_SQL.COLUMN_VALUE(CURS_ID, POS, L_BINARY_DOUBLE_VALUE);
        IF L_BINARY_DOUBLE_VALUE IS NULL THEN
          P_OBJECT.PUT_NULL(P_KEY);
        ELSE
          P_OBJECT.PUT(P_KEY, L_BINARY_DOUBLE_VALUE);
        END IF;
      ELSE
        RAISE_APPLICATION_ERROR(-20000, 'Invalid gvt_config: propertyColumnIndex ' || POS || ' must use NUMBER or BINARY_DOUBLE (found ' || COLUMN_TYPE_DETAIL(POS) || ').');
    END CASE;
  END PUT_NUMERIC_COLUMN_VALUE_AS_JSON;

  -- Parse and validate the single-property ordinal mapping contract. Mapping
  -- targets are checked against the cursor now; their element kind is checked
  -- later, after the first non-NULL element IDs have been discovered.
  PROCEDURE LOAD_EXTRA_CONFIG(P_CONFIG_JSON JSON) IS
    L_CONFIG_OBJ JSON_OBJECT_T;
    L_MAPPINGS_ELEMENT JSON_ELEMENT_T;
    L_MAPPINGS JSON_ARRAY_T;
    L_MAPPING_OBJ JSON_OBJECT_T;
    L_TARGET_INDEX NUMBER;
    L_SOURCE_INDEX NUMBER;
    L_TARGET_POS PLS_INTEGER;
    L_SOURCE_POS PLS_INTEGER;
  BEGIN
    L_CONFIG_OBJ := JSON_OBJECT_T(P_CONFIG_JSON);
    PROPERTY_NAME := L_CONFIG_OBJ.GET_STRING('propertyName');
    IF PROPERTY_NAME IS NULL OR TRIM(PROPERTY_NAME) IS NULL THEN
      RAISE_APPLICATION_ERROR(-20000, 'Invalid gvt_config: propertyName must be a non-empty string.');
    END IF;

    L_MAPPINGS_ELEMENT := L_CONFIG_OBJ.GET('mappings');
    IF L_MAPPINGS_ELEMENT IS NULL OR NOT L_MAPPINGS_ELEMENT.IS_ARRAY() THEN
      RAISE_APPLICATION_ERROR(-20000, 'Invalid gvt_config: mappings must be an array.');
    END IF;

    L_MAPPINGS := JSON_ARRAY_T(L_MAPPINGS_ELEMENT);
    IF L_MAPPINGS.GET_SIZE = 0 THEN
      RAISE_APPLICATION_ERROR(-20000, 'Invalid gvt_config: mappings must not be empty.');
    END IF;

    FOR MAPPING_INDEX IN 0 .. L_MAPPINGS.GET_SIZE - 1 LOOP
      IF NOT L_MAPPINGS.GET(MAPPING_INDEX).IS_OBJECT() THEN
        RAISE_APPLICATION_ERROR(-20000, 'Invalid gvt_config: every mapping must be an object.');
      END IF;

      L_MAPPING_OBJ := JSON_OBJECT_T(L_MAPPINGS.GET(MAPPING_INDEX));
      L_TARGET_INDEX := L_MAPPING_OBJ.GET_NUMBER('elementIdColumnIndex');
      L_SOURCE_INDEX := L_MAPPING_OBJ.GET_NUMBER('propertyColumnIndex');

      IF L_TARGET_INDEX IS NULL
        OR L_TARGET_INDEX != TRUNC(L_TARGET_INDEX)
        OR L_TARGET_INDEX < 1
        OR L_TARGET_INDEX > L_COLS THEN
        RAISE_APPLICATION_ERROR(-20000, 'Invalid gvt_config: elementIdColumnIndex must be a one-based cursor column ordinal.');
      END IF;

      IF L_SOURCE_INDEX IS NULL
        OR L_SOURCE_INDEX != TRUNC(L_SOURCE_INDEX)
        OR L_SOURCE_INDEX < 1
        OR L_SOURCE_INDEX > L_COLS THEN
        RAISE_APPLICATION_ERROR(-20000, 'Invalid gvt_config: propertyColumnIndex must be a one-based cursor column ordinal.');
      END IF;

      L_TARGET_POS := L_TARGET_INDEX;
      L_SOURCE_POS := L_SOURCE_INDEX;
      IF CONFIGURED_TARGET.EXISTS(L_TARGET_POS) AND CONFIGURED_TARGET(L_TARGET_POS) THEN
        RAISE_APPLICATION_ERROR(-20000, 'Invalid gvt_config: elementIdColumnIndex ' || L_TARGET_POS || ' is mapped more than once.');
      END IF;

      IF NOT IS_SUPPORTED_COLUMN(L_SOURCE_POS) THEN
        RAISE_APPLICATION_ERROR(-20000, 'Invalid gvt_config: propertyColumnIndex ' || L_SOURCE_POS || ' must use NUMBER or BINARY_DOUBLE (found ' || COLUMN_TYPE_DETAIL(L_SOURCE_POS) || ').');
      END IF;

      CONFIGURED_TARGET(L_TARGET_POS) := TRUE;
      EXTRA_PROPERTY_COUNT := EXTRA_PROPERTY_COUNT + 1;
      EXTRA_PROPERTY_MAPPINGS(EXTRA_PROPERTY_COUNT).TARGET_POS := L_TARGET_POS;
      EXTRA_PROPERTY_MAPPINGS(EXTRA_PROPERTY_COUNT).SOURCE_POS := L_SOURCE_POS;
    END LOOP;
  END LOAD_EXTRA_CONFIG;

  -- Validate configured extra-property targets after element-id columns have been discovered.
  PROCEDURE VALIDATE_EXTRA_TARGET_COLUMNS IS
  BEGIN
    IF EXTRA_TARGETS_VALIDATED THEN
      RETURN;
    END IF;

    FOR I IN 1 .. EXTRA_PROPERTY_COUNT LOOP
      IF NOT ELEMENT_ID_COLUMN_KIND.EXISTS(EXTRA_PROPERTY_MAPPINGS(I).TARGET_POS) THEN
        RAISE_APPLICATION_ERROR(-20000, 'Invalid gvt_config: elementIdColumnIndex ' || EXTRA_PROPERTY_MAPPINGS(I).TARGET_POS || ' must reference a projected vertex_id or edge_id column.');
      END IF;

      EXTRA_PROPERTY_MAPPINGS(I).TARGET_KIND := ELEMENT_ID_COLUMN_KIND(EXTRA_PROPERTY_MAPPINGS(I).TARGET_POS);
      IF EXTRA_PROPERTY_MAPPINGS(I).TARGET_KIND != 'VERTEX' THEN
        RAISE_APPLICATION_ERROR(
          -20000,
          'Invalid gvt_config: elementIdColumnIndex ' || EXTRA_PROPERTY_MAPPINGS(I).TARGET_POS ||
          ' references an edge_id column; extra properties can only target vertex_id columns.'
        );
      END IF;

      VERTEX_HAS_CONFIGURED_PROPERTIES := TRUE;
    END LOOP;

    EXTRA_TARGETS_VALIDATED := TRUE;
  END VALIDATE_EXTRA_TARGET_COLUMNS;

  -- Append an element id, using the compact property carrier for configured vertices.
  PROCEDURE APPEND_ELEMENT_ROW(
    P_ELEMENTS IN OUT JSON_ARRAY_T,
    POS PLS_INTEGER,
    P_ELEMENT_ID JSON
  ) IS
    L_ELEMENT_ROW JSON_OBJECT_T;
    L_SOURCE_POS PLS_INTEGER;
    L_USE_PROPERTY_CARRIER BOOLEAN;
  BEGIN
    ENSURE_SINGLE_GRAPH(P_ELEMENT_ID);

    L_USE_PROPERTY_CARRIER :=
      ELEMENT_ID_COLUMN_KIND(POS) = 'VERTEX' AND VERTEX_HAS_CONFIGURED_PROPERTIES;

    IF NOT L_USE_PROPERTY_CARRIER THEN
      P_ELEMENTS.APPEND(P_ELEMENT_ID);
      RETURN;
    END IF;

    L_ELEMENT_ROW := JSON_OBJECT_T();
    L_ELEMENT_ROW.PUT('id', JSON_ELEMENT_T.LOAD(P_ELEMENT_ID));

    FOR I IN 1 .. EXTRA_PROPERTY_COUNT LOOP
      IF EXTRA_PROPERTY_MAPPINGS(I).TARGET_POS = POS THEN
        L_SOURCE_POS := EXTRA_PROPERTY_MAPPINGS(I).SOURCE_POS;
        L_ELEMENT_ROW.PUT('propertyName', PROPERTY_NAME);
        PUT_NUMERIC_COLUMN_VALUE_AS_JSON(L_ELEMENT_ROW, 'propertyValue', L_SOURCE_POS);
        EXIT;
      END IF;
    END LOOP;

    P_ELEMENTS.APPEND(L_ELEMENT_ROW);
  END APPEND_ELEMENT_ROW;

  -- Append the current row's element ID when the cursor value is non-NULL.
  PROCEDURE APPEND_CURRENT_ELEMENT_IF_PRESENT(
    P_ELEMENTS IN OUT JSON_ARRAY_T,
    POS PLS_INTEGER
  ) IS
    L_CURRENT_ELEMENT_ID JSON;
  BEGIN
    SYS.DBMS_SQL.COLUMN_VALUE(CURS_ID, POS, L_CURRENT_ELEMENT_ID);

    IF L_CURRENT_ELEMENT_ID IS NULL THEN
      RETURN;
    END IF;

    APPEND_ELEMENT_ROW(P_ELEMENTS, POS, L_CURRENT_ELEMENT_ID);
  END APPEND_CURRENT_ELEMENT_IF_PRESENT;

  -- Validate a value in a column already identified as an element-id column.
  -- NULL is a valid absence of an optional matched element and is skipped.
  PROCEDURE VALIDATE_CURRENT_ELEMENT_IF_PRESENT(
    POS PLS_INTEGER,
    P_ELEMENT_ID JSON
  ) IS
    L_ELEMENT_KIND VARCHAR2(M_VCSIZ_4K);
  BEGIN
    IF P_ELEMENT_ID IS NULL THEN
      RETURN;
    END IF;

    IF NOT IS_ELEMENT_ID_JSON(P_ELEMENT_ID) THEN
      RAISE_APPLICATION_ERROR(
        -20000,
        'Invalid element ID column ' || POS ||
        ': a non-NULL row value is not a valid vertex_id or edge_id JSON payload.'
      );
    END IF;

    ENSURE_SINGLE_GRAPH(P_ELEMENT_ID);
    L_ELEMENT_KIND := ELEMENT_KIND_FOR_JSON(P_ELEMENT_ID);
    IF ELEMENT_ID_COLUMN_KIND.EXISTS(POS)
      AND ELEMENT_ID_COLUMN_KIND(POS) != L_ELEMENT_KIND THEN
      RAISE_APPLICATION_ERROR(
        -20000,
        'Invalid element ID column ' || POS ||
        ': element kind changed from ' || ELEMENT_ID_COLUMN_KIND(POS) ||
        ' to ' || L_ELEMENT_KIND || ' across cursor rows.'
      );
    END IF;
  END VALIDATE_CURRENT_ELEMENT_IF_PRESENT;

  PROCEDURE APPEND_DISCOVERED_ELEMENT_IDS_FOR_ROW;

  -- Discover JSON element-ID columns from the current row, classify them as
  -- vertex or edge columns, and append the row when it falls in the page.
  PROCEDURE DISCOVER_ELEMENT_ID_COLUMNS_FOR_ROW(P_APPEND_ROW BOOLEAN) IS
    L_ELEMENT_KIND VARCHAR2(M_VCSIZ_4K);
  BEGIN
    FOR POS IN 1 .. L_COLS LOOP
      IF TAB_REC(POS).COL_TYPE = JSON_TYPE_CODE THEN
        SYS.DBMS_SQL.COLUMN_VALUE(CURS_ID, POS, L_JSON);

        IF ELEMENT_ID_COLUMN_KIND.EXISTS(POS) THEN
          VALIDATE_CURRENT_ELEMENT_IF_PRESENT(POS, L_JSON);
          IF L_JSON IS NOT NULL THEN
            L_HAVING_ELEMENT_ID := TRUE;
          END IF;
        ELSIF L_JSON IS NOT NULL AND IS_ELEMENT_ID_JSON(L_JSON) THEN
          L_HAVING_ELEMENT_ID := TRUE;
          ENSURE_SINGLE_GRAPH(L_JSON);
          L_ELEMENT_KIND := ELEMENT_KIND_FOR_JSON(L_JSON);
          ELEMENT_ID_COLUMN_KIND(POS) := L_ELEMENT_KIND;

          IF L_ELEMENT_KIND = 'VERTEX' THEN
            VERTEX_ID_COLUMN_LIST.EXTEND;
            VERTEX_ID_COLUMN_LIST(V1) := POS;
            V1 := V1 + 1;
            VERTEX_COL_NAMES.APPEND(TAB_REC(POS).COL_NAME);
          ELSE
            EDGE_ID_COLUMN_LIST.EXTEND;
            EDGE_ID_COLUMN_LIST(E1) := POS;
            E1 := E1 + 1;
            EDGE_COL_NAMES.APPEND(TAB_REC(POS).COL_NAME);
          END IF;

          FOR I IN 1 .. EXTRA_PROPERTY_COUNT LOOP
            IF EXTRA_PROPERTY_MAPPINGS(I).TARGET_POS = POS THEN
              EXTRA_PROPERTY_MAPPINGS(I).TARGET_KIND := L_ELEMENT_KIND;
              IF L_ELEMENT_KIND = 'VERTEX' THEN
                VERTEX_HAS_CONFIGURED_PROPERTIES := TRUE;
              END IF;
            END IF;
          END LOOP;
          END IF;
        END IF;
    END LOOP;

    IF P_APPEND_ROW THEN
      APPEND_DISCOVERED_ELEMENT_IDS_FOR_ROW;
    END IF;
  END DISCOVER_ELEMENT_ID_COLUMNS_FOR_ROW;

  -- Append element IDs from the current rendered row using every position
  -- discovered so far, including columns first observed on earlier rows.
  PROCEDURE APPEND_DISCOVERED_ELEMENT_IDS_FOR_ROW IS
  BEGIN
    FOR I IN 1 .. VERTEX_ID_COLUMN_LIST.COUNT LOOP
      APPEND_CURRENT_ELEMENT_IF_PRESENT(VERTEX_TABLE, VERTEX_ID_COLUMN_LIST(I));
    END LOOP;

    FOR I IN 1 .. EDGE_ID_COLUMN_LIST.COUNT LOOP
      APPEND_CURRENT_ELEMENT_IF_PRESENT(EDGE_TABLE, EDGE_ID_COLUMN_LIST(I));
    END LOOP;
  END APPEND_DISCOVERED_ELEMENT_IDS_FOR_ROW;

  -- Add the array-level carrier marker and normalize bare vertex IDs discovered
  -- before a configured vertex target was observed. The downstream JSON builder
  -- uses this marker to distinguish property rows from ordinary element IDs.
  PROCEDURE FINALIZE_VERTEX_PROPERTY_CARRIERS IS
    L_CARRIER_TABLE JSON_ARRAY_T := JSON_ARRAY_T();
    L_ELEMENT JSON_ELEMENT_T;
    L_CARRIER JSON_OBJECT_T;
  BEGIN
    IF NOT VERTEX_HAS_CONFIGURED_PROPERTIES THEN
      RETURN;
    END IF;

    L_CARRIER := JSON_OBJECT_T();
    L_CARRIER.PUT('isPropertyCarrier', TRUE);
    L_CARRIER_TABLE.APPEND(L_CARRIER);

    FOR I IN 0 .. VERTEX_TABLE.GET_SIZE - 1 LOOP
      L_ELEMENT := VERTEX_TABLE.GET(I);
      IF L_ELEMENT.IS_OBJECT() AND JSON_OBJECT_T(L_ELEMENT).HAS('id') THEN
        L_CARRIER_TABLE.APPEND(L_ELEMENT);
      ELSE
        L_CARRIER := JSON_OBJECT_T();
        L_CARRIER.PUT('id', L_ELEMENT);
        L_CARRIER_TABLE.APPEND(L_CARRIER);
      END IF;
    END LOOP;

    VERTEX_TABLE := L_CARRIER_TABLE;
  END FINALIZE_VERTEX_PROPERTY_CARRIERS;

BEGIN
  -- Validate paging before touching the cursor.
  IF PAGE_START < 0
    OR (PAGE_SIZE IS NOT NULL AND PAGE_SIZE <= 0) THEN
    RAISE_APPLICATION_ERROR(-20000, 'Please provide valid values for page_start and page_size parameter. page_start should be an integer equal to or greater than 0. page_size should be an integer greater than 0.');
  END IF;

  -- Describe the cursor once so all later ordinal and type decisions use the
  -- final SELECT projection rather than GRAPH_TABLE's inner COLUMNS order.
  SYS.DBMS_SQL.DESCRIBE_COLUMNS2(
    C => CURS_ID,
    COL_CNT => L_COLS,
    DESC_T => TAB_REC
  );

  -- Define only the supported numeric algorithm outputs and JSON element IDs.
  FOR POS IN 1 .. L_COLS LOOP
    DEFINE_RESULT_COLUMN(POS);
  END LOOP;

  -- Load explicit extra-property mappings before scanning rows; target element
  -- kinds are finalized when their first non-NULL IDs are encountered.
  LOAD_EXTRA_CONFIG(GVT_CONFIG);
  LOOP
    -- Scan all rows to discover stable element-ID columns, but materialize only
    -- the requested page. This preserves metadata discovery across page bounds.
    FETCH_ROWS_INTEGER := SYS.DBMS_SQL.FETCH_ROWS(CURS_ID);
    IF FETCH_ROWS_INTEGER > 0 THEN
      COUNTER := COUNTER + 1;

      IF ((COUNTER > PAGE_START
      AND (PAGE_SIZE IS NULL OR COUNTER <= PAGE_START + PAGE_SIZE))
      OR (PAGE_SIZE IS NULL) ) THEN
        L_RENDER_ROW := TRUE;
      ELSE
        L_RENDER_ROW := FALSE;
      END IF;

      DISCOVER_ELEMENT_ID_COLUMNS_FOR_ROW(L_RENDER_ROW);

      IF L_RENDER_ROW THEN
        P1 := P1 + 1;

        IF (
          PAGE_SIZE IS NOT NULL
          AND P1 = PAGE_SIZE
        ) THEN
          EXIT;
        END IF;
      END IF;
    ELSIF FETCH_ROWS_INTEGER = 0 THEN
      isLastResultSet := TRUE;
      EXIT;
    END IF;
  END LOOP;

  -- A non-empty result without any element IDs cannot produce a graph result;
  -- distinguish an invalid projection from a page start beyond the result set.
  IF NOT L_HAVING_ELEMENT_ID AND COUNTER != 0 THEN
    IF COUNTER < PAGE_START THEN
      RAISE_APPLICATION_ERROR(-20000, 'page_start index exceeds the total number of rows returned. Please reset page_start to a valid value within the range of available results.');
    ELSIF COUNTER > PAGE_START THEN
      RAISE_APPLICATION_ERROR(-20000, 'Please add vertex_id/edge_id to the COLUMNS clause and project the corresponding column name in the SELECT clause.');
    END IF;
  END IF;

  -- Validate configured targets after element kinds are discovered, including IDs before the requested page.
  IF L_HAVING_ELEMENT_ID THEN
    VALIDATE_EXTRA_TARGET_COLUMNS;
  END IF;

  -- Finalize the vertex carrier before delegating property lookup and graph
  -- assembly to the shared JSON builder.
  FINALIZE_VERTEX_PROPERTY_CARRIERS;

  JSON_FILE := ORA_GRAPH_BUILD_JSON_USING_JSON_ARRAY(
    VERTEX_TABLE,
    EDGE_TABLE,
    P1,
    GRAPHNAME,
    GRAPHOWNER
  );
  -- Add driver-facing column names and pagination state to the shared result.
  L_JSON_OBJ := JSON_OBJECT_T(JSON_FILE);
  L_JSON_OBJ.PUT('vertexIdColumnNames', VERTEX_COL_NAMES);
  L_JSON_OBJ.PUT('edgeIdColumnNames', EDGE_COL_NAMES);
  IF isLastResultSet OR PAGE_SIZE IS NULL THEN
    L_JSON_OBJ.PUT('isLastResultSet', TRUE);
  ELSE
    IF P1 < PAGE_SIZE THEN
      L_JSON_OBJ.PUT('isLastResultSet', TRUE);
    ELSE
      L_JSON_OBJ.PUT('isLastResultSet', FALSE);
    END IF;
  END IF;

  RETURN L_JSON_OBJ.TO_CLOB();
END ORA_SQLGRAPH_JSON_GVT_CONFIG;
/

CREATE OR REPLACE FUNCTION ORA_SQLGRAPH_VALIDATE_GRAPH_ALGORITHM_QUERY (
  QUERY_TEXT VARCHAR2
) RETURN CLOB
  AUTHID CURRENT_USER IS
  -- Validate the narrow DBMS_OGA graph-algorithm query shape accepted by the
  -- driver. Return a normalized query for the inference and rendering stages;
  -- reject uncertain shapes instead of allowing them to produce a wrong map.
  M_MATCH_QUERY VARCHAR2(32767);
  C_INVALID_GRAPH_ALGORITHM_QUERY_MESSAGE CONSTANT VARCHAR2(32767) :=
    'isGraphAlgorithmQuery requires a direct SELECT DBMS_OGA GRAPH_TABLE query with PROPERTY(VERTEX OUTPUT ...).';

  -- Compare unquoted identifiers case-insensitively while preserving the
  -- exact characters inside a quoted identifier.
  FUNCTION NORMALIZE_ALIAS(P_IDENTIFIER VARCHAR2) RETURN VARCHAR2 IS
    L_IDENTIFIER VARCHAR2(4000) := TRIM(P_IDENTIFIER);
  BEGIN
    IF L_IDENTIFIER IS NULL THEN
      RETURN NULL;
    END IF;

    IF SUBSTR(L_IDENTIFIER, 1, 1) = '"' AND SUBSTR(L_IDENTIFIER, -1) = '"' THEN
      RETURN REPLACE(SUBSTR(L_IDENTIFIER, 2, LENGTH(L_IDENTIFIER) - 2), '""', '"');
    END IF;

    RETURN UPPER(L_IDENTIFIER);
  END NORMALIZE_ALIAS;

  -- Hide comments and quoted literals, and collapse whitespace only outside
  -- quoted identifiers so matching does not depend on query formatting.
  FUNCTION NORMALIZE_QUERY_FOR_MATCHING(P_QUERY VARCHAR2) RETURN VARCHAR2 IS
    L_QUERY VARCHAR2(32767) := P_QUERY;
    L_NORMALIZED VARCHAR2(32767) := '';
    L_LENGTH PLS_INTEGER := NVL(LENGTH(P_QUERY), 0);
    L_POS PLS_INTEGER := 1;
    L_DELIMITER VARCHAR2(1);
    L_CLOSING_DELIMITER VARCHAR2(1);
    L_CLOSED BOOLEAN;

    PROCEDURE APPEND_SPACE IS
    BEGIN
      IF L_NORMALIZED IS NULL OR SUBSTR(L_NORMALIZED, -1, 1) != ' ' THEN
        L_NORMALIZED := L_NORMALIZED || ' ';
      END IF;
    END APPEND_SPACE;
  BEGIN
    WHILE L_POS <= L_LENGTH LOOP
      IF SUBSTR(L_QUERY, L_POS, 2) = '/*' THEN
        APPEND_SPACE;
        L_POS := L_POS + 2;
        L_CLOSED := FALSE;
        WHILE L_POS <= L_LENGTH LOOP
          IF SUBSTR(L_QUERY, L_POS, 2) = '*/' THEN
            L_POS := L_POS + 2;
            L_CLOSED := TRUE;
            EXIT;
          END IF;
          L_POS := L_POS + 1;
        END LOOP;

        IF NOT L_CLOSED THEN
          RAISE_APPLICATION_ERROR(-20000, 'VALIDATE cannot safely analyze QUERY_TEXT: unterminated block comment.');
        END IF;
      ELSIF SUBSTR(L_QUERY, L_POS, 2) = '--' THEN
        APPEND_SPACE;
        L_POS := L_POS + 2;
        WHILE L_POS <= L_LENGTH
          AND SUBSTR(L_QUERY, L_POS, 1) NOT IN (CHR(10), CHR(13))
        LOOP
          L_POS := L_POS + 1;
        END LOOP;
      ELSIF SUBSTR(L_QUERY, L_POS, 2) = '//'
        AND (
          L_POS = 1
          OR SUBSTR(L_QUERY, L_POS - 1, 1) IN (' ', CHR(9), CHR(10), CHR(13))
        ) THEN
        APPEND_SPACE;
        L_POS := L_POS + 2;
        WHILE L_POS <= L_LENGTH
          AND SUBSTR(L_QUERY, L_POS, 1) NOT IN (CHR(10), CHR(13))
        LOOP
          L_POS := L_POS + 1;
        END LOOP;
      ELSIF LOWER(SUBSTR(L_QUERY, L_POS, 1)) = 'q'
        AND SUBSTR(L_QUERY, L_POS + 1, 1) = '''' THEN
        L_DELIMITER := SUBSTR(L_QUERY, L_POS + 2, 1);
        L_CLOSING_DELIMITER := CASE L_DELIMITER
          WHEN '[' THEN ']'
          WHEN '{' THEN '}'
          WHEN '(' THEN ')'
          WHEN '<' THEN '>'
          ELSE L_DELIMITER
        END;

        IF L_DELIMITER IS NULL THEN
          L_NORMALIZED := L_NORMALIZED || SUBSTR(L_QUERY, L_POS, 1);
          L_POS := L_POS + 1;
        ELSE
          APPEND_SPACE;
          L_POS := L_POS + 3;
          L_CLOSED := FALSE;
          WHILE L_POS <= L_LENGTH LOOP
            IF SUBSTR(L_QUERY, L_POS, 1) = L_CLOSING_DELIMITER
              AND SUBSTR(L_QUERY, L_POS + 1, 1) = '''' THEN
              L_POS := L_POS + 2;
              L_CLOSED := TRUE;
              EXIT;
            END IF;
            L_POS := L_POS + 1;
          END LOOP;

          IF NOT L_CLOSED THEN
            RAISE_APPLICATION_ERROR(-20000, 'VALIDATE cannot safely analyze QUERY_TEXT: unterminated quoted literal.');
          END IF;
        END IF;
      ELSIF SUBSTR(L_QUERY, L_POS, 1) = '''' THEN
        APPEND_SPACE;
        L_POS := L_POS + 1;
        L_CLOSED := FALSE;
        WHILE L_POS <= L_LENGTH LOOP
          IF SUBSTR(L_QUERY, L_POS, 1) = '''' THEN
            IF SUBSTR(L_QUERY, L_POS + 1, 1) = '''' THEN
              L_POS := L_POS + 2;
            ELSE
              L_POS := L_POS + 1;
              L_CLOSED := TRUE;
              EXIT;
            END IF;
          ELSE
            L_POS := L_POS + 1;
          END IF;
        END LOOP;

        IF NOT L_CLOSED THEN
          RAISE_APPLICATION_ERROR(-20000, 'VALIDATE cannot safely analyze QUERY_TEXT: unterminated quoted literal.');
        END IF;
      ELSIF SUBSTR(L_QUERY, L_POS, 1) = '"' THEN
        L_NORMALIZED := L_NORMALIZED || '"';
        L_POS := L_POS + 1;
        L_CLOSED := FALSE;
        WHILE L_POS <= L_LENGTH LOOP
          L_NORMALIZED := L_NORMALIZED || SUBSTR(L_QUERY, L_POS, 1);
          IF SUBSTR(L_QUERY, L_POS, 1) = '"' THEN
            IF SUBSTR(L_QUERY, L_POS + 1, 1) = '"' THEN
              L_NORMALIZED := L_NORMALIZED || '"';
              L_POS := L_POS + 2;
            ELSE
              L_POS := L_POS + 1;
              L_CLOSED := TRUE;
              EXIT;
            END IF;
          ELSE
            L_POS := L_POS + 1;
          END IF;
        END LOOP;

        IF NOT L_CLOSED THEN
          RAISE_APPLICATION_ERROR(-20000, 'VALIDATE cannot safely analyze QUERY_TEXT: unterminated quoted identifier.');
        END IF;
      ELSIF SUBSTR(L_QUERY, L_POS, 1) IN (' ', CHR(9), CHR(10), CHR(11), CHR(12), CHR(13)) THEN
        APPEND_SPACE;
        L_POS := L_POS + 1;
      ELSE
        L_NORMALIZED := L_NORMALIZED || SUBSTR(L_QUERY, L_POS, 1);
        L_POS := L_POS + 1;
      END IF;
    END LOOP;

    RETURN TRIM(L_NORMALIZED);
  END NORMALIZE_QUERY_FOR_MATCHING;

  -- Used to ensure keywords such as FROM and GRAPH_TABLE are matched as whole
  -- tokens rather than as substrings of identifiers.
  FUNCTION IS_SQL_TOKEN_CHARACTER(P_CHARACTER VARCHAR2) RETURN BOOLEAN IS
  BEGIN
    RETURN P_CHARACTER IS NOT NULL
      AND INSTR(
        'ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789_$#',
        P_CHARACTER
      ) > 0;
  END IS_SQL_TOKEN_CHARACTER;

  -- Find the closing quote, honoring doubled quotes inside an identifier.
  FUNCTION QUOTED_IDENTIFIER_END(
    P_QUERY VARCHAR2,
    P_START_POSITION PLS_INTEGER
  ) RETURN PLS_INTEGER IS
    L_POS PLS_INTEGER := P_START_POSITION + 1;
  BEGIN
    WHILE L_POS <= LENGTH(P_QUERY) LOOP
      IF SUBSTR(P_QUERY, L_POS, 1) = '"' THEN
        IF SUBSTR(P_QUERY, L_POS + 1, 1) = '"' THEN
          L_POS := L_POS + 2;
        ELSE
          RETURN L_POS;
        END IF;
      ELSE
        L_POS := L_POS + 1;
      END IF;
    END LOOP;

    RAISE_APPLICATION_ERROR(-20000, 'VALIDATE cannot safely analyze QUERY_TEXT: unterminated quoted identifier.');
    RETURN NULL;
  END QUOTED_IDENTIFIER_END;

  -- A semicolon outside a quoted identifier is a statement separator, not part
  -- of the single query shape accepted by this validator.
  FUNCTION HAS_UNQUOTED_SEMICOLON(P_QUERY VARCHAR2) RETURN BOOLEAN IS
    L_POS PLS_INTEGER := 1;
  BEGIN
    WHILE L_POS <= LENGTH(P_QUERY) LOOP
      IF SUBSTR(P_QUERY, L_POS, 1) = '"' THEN
        L_POS := QUOTED_IDENTIFIER_END(P_QUERY, L_POS) + 1;
      ELSIF SUBSTR(P_QUERY, L_POS, 1) = ';' THEN
        RETURN TRUE;
      ELSE
        L_POS := L_POS + 1;
      END IF;
    END LOOP;

    RETURN FALSE;
  END HAS_UNQUOTED_SEMICOLON;

  -- Return the text before the top-level FROM GRAPH_TABLE clause. Parentheses
  -- and quoted identifiers are skipped so nested expressions do not terminate
  -- the outer SELECT scan prematurely.
  FUNCTION EXTRACT_OUTER_SELECT_LIST(P_QUERY VARCHAR2) RETURN VARCHAR2 IS
    L_POS PLS_INTEGER := 7;
    L_FROM_POS PLS_INTEGER;
    L_AFTER_FROM_POS PLS_INTEGER;
    L_DEPTH PLS_INTEGER := 0;
    L_QUERY_UPPER VARCHAR2(32767) := UPPER(P_QUERY);
  BEGIN
    IF SUBSTR(L_QUERY_UPPER, 1, 6) != 'SELECT' THEN
      RAISE_APPLICATION_ERROR(-20000, 'VALIDATE cannot safely analyze the outer SELECT. Use ORA_SQLGRAPH_JSON_GVT_CONFIG with explicit column positions in the result cursor.');
    END IF;

    WHILE L_POS <= LENGTH(P_QUERY) LOOP
      IF SUBSTR(P_QUERY, L_POS, 1) = '"' THEN
        L_POS := QUOTED_IDENTIFIER_END(P_QUERY, L_POS) + 1;
      ELSIF SUBSTR(P_QUERY, L_POS, 1) = '(' THEN
        L_DEPTH := L_DEPTH + 1;
        L_POS := L_POS + 1;
      ELSIF SUBSTR(P_QUERY, L_POS, 1) = ')' THEN
        L_DEPTH := L_DEPTH - 1;
        IF L_DEPTH < 0 THEN
          RAISE_APPLICATION_ERROR(-20000, 'VALIDATE cannot safely analyze the outer SELECT. Use ORA_SQLGRAPH_JSON_GVT_CONFIG with explicit column positions in the result cursor.');
        END IF;
        L_POS := L_POS + 1;
      ELSIF L_DEPTH = 0
        AND SUBSTR(L_QUERY_UPPER, L_POS, 4) = 'FROM'
        AND NOT IS_SQL_TOKEN_CHARACTER(SUBSTR(P_QUERY, L_POS - 1, 1))
        AND NOT IS_SQL_TOKEN_CHARACTER(SUBSTR(P_QUERY, L_POS + 4, 1)) THEN
        L_AFTER_FROM_POS := L_POS + 4;
        WHILE SUBSTR(P_QUERY, L_AFTER_FROM_POS, 1) IN (' ', CHR(9), CHR(10), CHR(13)) LOOP
          L_AFTER_FROM_POS := L_AFTER_FROM_POS + 1;
        END LOOP;

        IF SUBSTR(L_QUERY_UPPER, L_AFTER_FROM_POS, 11) = 'GRAPH_TABLE'
          AND NOT IS_SQL_TOKEN_CHARACTER(SUBSTR(P_QUERY, L_AFTER_FROM_POS - 1, 1))
          AND NOT IS_SQL_TOKEN_CHARACTER(SUBSTR(P_QUERY, L_AFTER_FROM_POS + 11, 1)) THEN
          IF L_FROM_POS IS NOT NULL THEN
            RAISE_APPLICATION_ERROR(-20000, 'VALIDATE supports only one direct outer GRAPH_TABLE source. Use ORA_SQLGRAPH_JSON_GVT_CONFIG with explicit column positions in the result cursor.');
          END IF;

          L_FROM_POS := L_POS;
          L_POS := L_AFTER_FROM_POS + 11;
          CONTINUE;
        END IF;

        RAISE_APPLICATION_ERROR(-20000, 'VALIDATE supports only a direct outer SELECT from GRAPH_TABLE. Use ORA_SQLGRAPH_JSON_GVT_CONFIG with explicit column positions in the result cursor.');
      ELSIF L_DEPTH = 0
        AND L_FROM_POS IS NOT NULL
        AND SUBSTR(L_QUERY_UPPER, L_POS, 11) = 'GRAPH_TABLE'
        AND NOT IS_SQL_TOKEN_CHARACTER(SUBSTR(P_QUERY, L_POS - 1, 1))
        AND NOT IS_SQL_TOKEN_CHARACTER(SUBSTR(P_QUERY, L_POS + 11, 1)) THEN
        RAISE_APPLICATION_ERROR(-20000, 'VALIDATE supports only one direct outer GRAPH_TABLE source. Use ORA_SQLGRAPH_JSON_GVT_CONFIG with explicit column positions in the result cursor.');
      ELSE
        L_POS := L_POS + 1;
      END IF;
    END LOOP;

    IF L_FROM_POS IS NOT NULL THEN
      RETURN TRIM(SUBSTR(P_QUERY, 7, L_FROM_POS - 7));
    END IF;

    RAISE_APPLICATION_ERROR(-20000, 'VALIDATE supports only a direct outer SELECT from GRAPH_TABLE. Use ORA_SQLGRAPH_JSON_GVT_CONFIG with explicit column positions in the result cursor.');
    RETURN NULL;
  END EXTRACT_OUTER_SELECT_LIST;

  -- Extract the GRAPH_TABLE COLUMNS(...) contents for the PROPERTY(...) shape
  -- check; return NULL when no well-formed COLUMNS clause is found.
  FUNCTION EXTRACT_COLUMNS_LIST(P_QUERY VARCHAR2) RETURN VARCHAR2 IS
    L_POS PLS_INTEGER := 1;
    L_AFTER_COLUMNS_POS PLS_INTEGER;
    L_OPEN_POS PLS_INTEGER;
    L_DEPTH PLS_INTEGER;
    L_QUERY_UPPER VARCHAR2(32767) := UPPER(P_QUERY);
  BEGIN
    WHILE L_POS <= LENGTH(P_QUERY) LOOP
      IF SUBSTR(P_QUERY, L_POS, 1) = '"' THEN
        L_POS := QUOTED_IDENTIFIER_END(P_QUERY, L_POS) + 1;
      ELSIF SUBSTR(L_QUERY_UPPER, L_POS, 7) = 'COLUMNS'
        AND NOT IS_SQL_TOKEN_CHARACTER(SUBSTR(P_QUERY, L_POS - 1, 1))
        AND NOT IS_SQL_TOKEN_CHARACTER(SUBSTR(P_QUERY, L_POS + 7, 1)) THEN
        L_AFTER_COLUMNS_POS := L_POS + 7;
        WHILE SUBSTR(P_QUERY, L_AFTER_COLUMNS_POS, 1) IN (' ', CHR(9), CHR(10), CHR(13)) LOOP
          L_AFTER_COLUMNS_POS := L_AFTER_COLUMNS_POS + 1;
        END LOOP;

        IF SUBSTR(P_QUERY, L_AFTER_COLUMNS_POS, 1) = '(' THEN
          L_OPEN_POS := L_AFTER_COLUMNS_POS;
          L_DEPTH := 1;
          L_POS := L_OPEN_POS + 1;

          WHILE L_POS <= LENGTH(P_QUERY) LOOP
            IF SUBSTR(P_QUERY, L_POS, 1) = '"' THEN
              L_POS := QUOTED_IDENTIFIER_END(P_QUERY, L_POS) + 1;
            ELSIF SUBSTR(P_QUERY, L_POS, 1) = '(' THEN
              L_DEPTH := L_DEPTH + 1;
              L_POS := L_POS + 1;
            ELSIF SUBSTR(P_QUERY, L_POS, 1) = ')' THEN
              L_DEPTH := L_DEPTH - 1;
              IF L_DEPTH = 0 THEN
                RETURN TRIM(SUBSTR(P_QUERY, L_OPEN_POS + 1, L_POS - L_OPEN_POS - 1));
              END IF;
              L_POS := L_POS + 1;
            ELSE
              L_POS := L_POS + 1;
            END IF;
          END LOOP;

          RAISE_APPLICATION_ERROR(-20000, 'VALIDATE cannot safely analyze QUERY_TEXT: unterminated COLUMNS clause.');
        END IF;
      ELSE
        L_POS := L_POS + 1;
      END IF;
    END LOOP;

    RETURN NULL;
  END EXTRACT_COLUMNS_LIST;

  -- Apply the intentionally conservative public contract: one direct
  -- GRAPH_TABLE source, an executable DBMS_OGA call, and a vertex output
  -- property. More complex SQL must use explicit column positions in the result cursor instead.
  FUNCTION IS_SIMPLE_DBMS_OGA_QUERY(
    P_QUERY       VARCHAR2,
    P_MATCH_QUERY OUT VARCHAR2
  ) RETURN BOOLEAN IS
    L_OUTER_SELECT_LIST VARCHAR2(32767);
  BEGIN
    BEGIN
      P_MATCH_QUERY := NORMALIZE_QUERY_FOR_MATCHING(P_QUERY);
    EXCEPTION
      WHEN OTHERS THEN
        RETURN FALSE;
    END;

    IF SUBSTR(UPPER(TRIM(P_MATCH_QUERY)), 1, 6) != 'SELECT' THEN
      RETURN FALSE;
    END IF;

    IF HAS_UNQUOTED_SEMICOLON(P_MATCH_QUERY) THEN
      RETURN FALSE;
    END IF;

    -- Only an executable package call qualifies. Comments and literals have
    -- already been made opaque by NORMALIZE_QUERY_FOR_MATCHING.
    IF NOT REGEXP_LIKE(
      P_MATCH_QUERY,
      '(^|[^[:alnum:]_$#])("DBMS_OGA"|DBMS_OGA)[[:space:]]*\.[[:space:]]*[[:alpha:]_][[:alnum:]_$#]*[[:space:]]*\(',
      'in'
    ) THEN
      RETURN FALSE;
    END IF;

    IF NOT REGEXP_LIKE(
      P_MATCH_QUERY,
      'PROPERTY[[:space:]]*\([[:space:]]*VERTEX[[:space:]]+OUTPUT[[:space:]]+("[^"]+"|[[:alpha:]_][[:alnum:]_$#]*)',
      'in'
    ) THEN
      RETURN FALSE;
    END IF;

    -- Set-operation branches and other non-direct shapes are rejected.
    -- This is deliberately conservative.
    IF REGEXP_LIKE(
      P_MATCH_QUERY,
      '(^|[^[:alnum:]_$#])(UNION|INTERSECT|MINUS)([^[:alnum:]_$#]|$)',
      'in'
    ) THEN
      RETURN FALSE;
    END IF;

    BEGIN
      L_OUTER_SELECT_LIST := EXTRACT_OUTER_SELECT_LIST(P_MATCH_QUERY);
    EXCEPTION
      WHEN OTHERS THEN
        RETURN FALSE;
    END;

    RETURN L_OUTER_SELECT_LIST IS NOT NULL;
  END IS_SIMPLE_DBMS_OGA_QUERY;
  -- Normalize and validate before any cursor inspection or result rendering.
  -- The caller receives the normalized text used by the inference function.
BEGIN
  IF NOT IS_SIMPLE_DBMS_OGA_QUERY(QUERY_TEXT, M_MATCH_QUERY) THEN
    RAISE_APPLICATION_ERROR(-20000, C_INVALID_GRAPH_ALGORITHM_QUERY_MESSAGE);
  END IF;

  RETURN TO_CLOB(M_MATCH_QUERY);
END ORA_SQLGRAPH_VALIDATE_GRAPH_ALGORITHM_QUERY;
/

CREATE OR REPLACE FUNCTION ORA_SQLGRAPH_INFER_GVT_CONFIG_NORMALIZED (
  NORMALIZED_QUERY_TEXT VARCHAR2,
  CURS_ID INTEGER
) RETURN CLOB
  AUTHID CURRENT_USER IS
  -- Infer the gvt_config mapping from a query already validated and normalized
  -- by ORA_SQLGRAPH_VALIDATE_GRAPH_ALGORITHM_QUERY. Cursor metadata supplies
  -- the final one-based column ordinals; normalized text relates output-property
  -- projections to their element IDs.
  M_VCSIZ_4K CONSTANT PLS_INTEGER := 4000;
  L_MATCH_QUERY VARCHAR2(32767);
  L_COLS INTEGER;
  TAB_REC SYS.DBMS_SQL.DESC_TAB2;
  TYPE VERTEX_NAME_TAB IS TABLE OF VARCHAR2(M_VCSIZ_4K) INDEX BY PLS_INTEGER;
  L_GVT_CONFIG_TEXT CLOB;
  C_MISSING_ELEMENT_ID_MESSAGE CONSTANT VARCHAR2(32767) :=
    'Please add vertex_id/edge_id to the COLUMNS clause and project the corresponding column name in the SELECT clause.';
  C_GVT_CONFIG_INFERENCE_MESSAGE CONSTANT VARCHAR2(32767) :=
    'Unable to infer GVT configuration for the DBMS_OGA graph algorithm query.';
  E_MISSING_ELEMENT_ID EXCEPTION;

  -- Normalize aliases for matching while preserving the contents of quoted
  -- identifiers.
  FUNCTION NORMALIZE_ALIAS(P_IDENTIFIER VARCHAR2) RETURN VARCHAR2 IS
    L_IDENTIFIER VARCHAR2(M_VCSIZ_4K) := TRIM(P_IDENTIFIER);
  BEGIN
    IF L_IDENTIFIER IS NULL THEN
      RETURN NULL;
    END IF;

    IF SUBSTR(L_IDENTIFIER, 1, 1) = '"' AND SUBSTR(L_IDENTIFIER, -1) = '"' THEN
      RETURN REPLACE(SUBSTR(L_IDENTIFIER, 2, LENGTH(L_IDENTIFIER) - 2), '""', '"');
    END IF;

    RETURN UPPER(L_IDENTIFIER);
  END NORMALIZE_ALIAS;

  -- Recognize identifier characters so keyword scans match complete tokens.
  FUNCTION IS_SQL_TOKEN_CHARACTER(P_CHARACTER VARCHAR2) RETURN BOOLEAN IS
  BEGIN
    RETURN P_CHARACTER IS NOT NULL
      AND INSTR(
        'ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789_$#',
        P_CHARACTER
      ) > 0;
  END IS_SQL_TOKEN_CHARACTER;

  -- Find the end of a quoted identifier, including escaped double quotes.
  FUNCTION QUOTED_IDENTIFIER_END(
    P_QUERY VARCHAR2,
    P_START_POSITION PLS_INTEGER
  ) RETURN PLS_INTEGER IS
    L_POS PLS_INTEGER := P_START_POSITION + 1;
  BEGIN
    WHILE L_POS <= LENGTH(P_QUERY) LOOP
      IF SUBSTR(P_QUERY, L_POS, 1) = '"' THEN
        IF SUBSTR(P_QUERY, L_POS + 1, 1) = '"' THEN
          L_POS := L_POS + 2;
        ELSE
          RETURN L_POS;
        END IF;
      ELSE
        L_POS := L_POS + 1;
      END IF;
    END LOOP;

    RAISE_APPLICATION_ERROR(-20000, 'INFER cannot safely analyze QUERY_TEXT: unterminated quoted identifier.');
    RETURN NULL;
  END QUOTED_IDENTIFIER_END;

  -- Isolate the outer SELECT list. The final cursor order is established by
  -- DBMS_SQL.DESCRIBE_COLUMNS2, while this text is used for alias matching.
  FUNCTION EXTRACT_OUTER_SELECT_LIST(P_QUERY VARCHAR2) RETURN VARCHAR2 IS
    L_POS PLS_INTEGER := 7;
    L_FROM_POS PLS_INTEGER;
    L_AFTER_FROM_POS PLS_INTEGER;
    L_DEPTH PLS_INTEGER := 0;
    L_QUERY_UPPER VARCHAR2(32767) := UPPER(P_QUERY);
  BEGIN
    IF SUBSTR(L_QUERY_UPPER, 1, 6) != 'SELECT' THEN
      RAISE_APPLICATION_ERROR(-20000, 'INFER cannot safely analyze the outer SELECT. Use ORA_SQLGRAPH_JSON_GVT_CONFIG with explicit column positions in the result cursor.');
    END IF;

    WHILE L_POS <= LENGTH(P_QUERY) LOOP
      IF SUBSTR(P_QUERY, L_POS, 1) = '"' THEN
        L_POS := QUOTED_IDENTIFIER_END(P_QUERY, L_POS) + 1;
      ELSIF SUBSTR(P_QUERY, L_POS, 1) = '(' THEN
        L_DEPTH := L_DEPTH + 1;
        L_POS := L_POS + 1;
      ELSIF SUBSTR(P_QUERY, L_POS, 1) = ')' THEN
        L_DEPTH := L_DEPTH - 1;
        IF L_DEPTH < 0 THEN
          RAISE_APPLICATION_ERROR(-20000, 'INFER cannot safely analyze the outer SELECT. Use ORA_SQLGRAPH_JSON_GVT_CONFIG with explicit column positions in the result cursor.');
        END IF;
        L_POS := L_POS + 1;
      ELSIF L_DEPTH = 0
        AND SUBSTR(L_QUERY_UPPER, L_POS, 4) = 'FROM'
        AND NOT IS_SQL_TOKEN_CHARACTER(SUBSTR(P_QUERY, L_POS - 1, 1))
        AND NOT IS_SQL_TOKEN_CHARACTER(SUBSTR(P_QUERY, L_POS + 4, 1)) THEN
        L_AFTER_FROM_POS := L_POS + 4;
        WHILE SUBSTR(P_QUERY, L_AFTER_FROM_POS, 1) IN (' ', CHR(9), CHR(10), CHR(13)) LOOP
          L_AFTER_FROM_POS := L_AFTER_FROM_POS + 1;
        END LOOP;

        IF SUBSTR(L_QUERY_UPPER, L_AFTER_FROM_POS, 11) = 'GRAPH_TABLE'
          AND NOT IS_SQL_TOKEN_CHARACTER(SUBSTR(P_QUERY, L_AFTER_FROM_POS - 1, 1))
          AND NOT IS_SQL_TOKEN_CHARACTER(SUBSTR(P_QUERY, L_AFTER_FROM_POS + 11, 1)) THEN
          IF L_FROM_POS IS NOT NULL THEN
            RAISE_APPLICATION_ERROR(-20000, 'INFER supports only one direct outer GRAPH_TABLE source. Use ORA_SQLGRAPH_JSON_GVT_CONFIG with explicit column positions in the result cursor.');
          END IF;

          L_FROM_POS := L_POS;
          L_POS := L_AFTER_FROM_POS + 11;
          CONTINUE;
        END IF;

        RAISE_APPLICATION_ERROR(-20000, 'INFER supports only a direct outer SELECT from GRAPH_TABLE. Use ORA_SQLGRAPH_JSON_GVT_CONFIG with explicit column positions in the result cursor.');
      ELSIF L_DEPTH = 0
        AND L_FROM_POS IS NOT NULL
        AND SUBSTR(L_QUERY_UPPER, L_POS, 11) = 'GRAPH_TABLE'
        AND NOT IS_SQL_TOKEN_CHARACTER(SUBSTR(P_QUERY, L_POS - 1, 1))
        AND NOT IS_SQL_TOKEN_CHARACTER(SUBSTR(P_QUERY, L_POS + 11, 1)) THEN
        RAISE_APPLICATION_ERROR(-20000, 'INFER supports only one direct outer GRAPH_TABLE source. Use ORA_SQLGRAPH_JSON_GVT_CONFIG with explicit column positions in the result cursor.');
      ELSE
        L_POS := L_POS + 1;
      END IF;
    END LOOP;

    IF L_FROM_POS IS NOT NULL THEN
      RETURN TRIM(SUBSTR(P_QUERY, 7, L_FROM_POS - 7));
    END IF;

    RAISE_APPLICATION_ERROR(-20000, 'INFER supports only a direct outer SELECT from GRAPH_TABLE. Use ORA_SQLGRAPH_JSON_GVT_CONFIG with explicit column positions in the result cursor.');
    RETURN NULL;
  END EXTRACT_OUTER_SELECT_LIST;

  -- Isolate GRAPH_TABLE's COLUMNS(...) list so direct output projections can
  -- be distinguished from computed expressions.
  FUNCTION EXTRACT_COLUMNS_LIST(P_QUERY VARCHAR2) RETURN VARCHAR2 IS
    L_POS PLS_INTEGER := 1;
    L_AFTER_COLUMNS_POS PLS_INTEGER;
    L_OPEN_POS PLS_INTEGER;
    L_DEPTH PLS_INTEGER;
    L_QUERY_UPPER VARCHAR2(32767) := UPPER(P_QUERY);
  BEGIN
    WHILE L_POS <= LENGTH(P_QUERY) LOOP
      IF SUBSTR(P_QUERY, L_POS, 1) = '"' THEN
        L_POS := QUOTED_IDENTIFIER_END(P_QUERY, L_POS) + 1;
      ELSIF SUBSTR(L_QUERY_UPPER, L_POS, 7) = 'COLUMNS'
        AND NOT IS_SQL_TOKEN_CHARACTER(SUBSTR(P_QUERY, L_POS - 1, 1))
        AND NOT IS_SQL_TOKEN_CHARACTER(SUBSTR(P_QUERY, L_POS + 7, 1)) THEN
        L_AFTER_COLUMNS_POS := L_POS + 7;
        WHILE SUBSTR(P_QUERY, L_AFTER_COLUMNS_POS, 1) IN (' ', CHR(9), CHR(10), CHR(13)) LOOP
          L_AFTER_COLUMNS_POS := L_AFTER_COLUMNS_POS + 1;
        END LOOP;

        IF SUBSTR(P_QUERY, L_AFTER_COLUMNS_POS, 1) = '(' THEN
          L_OPEN_POS := L_AFTER_COLUMNS_POS;
          L_DEPTH := 1;
          L_POS := L_OPEN_POS + 1;

          WHILE L_POS <= LENGTH(P_QUERY) LOOP
            IF SUBSTR(P_QUERY, L_POS, 1) = '"' THEN
              L_POS := QUOTED_IDENTIFIER_END(P_QUERY, L_POS) + 1;
            ELSIF SUBSTR(P_QUERY, L_POS, 1) = '(' THEN
              L_DEPTH := L_DEPTH + 1;
              L_POS := L_POS + 1;
            ELSIF SUBSTR(P_QUERY, L_POS, 1) = ')' THEN
              L_DEPTH := L_DEPTH - 1;
              IF L_DEPTH = 0 THEN
                RETURN TRIM(SUBSTR(P_QUERY, L_OPEN_POS + 1, L_POS - L_OPEN_POS - 1));
              END IF;
              L_POS := L_POS + 1;
            ELSE
              L_POS := L_POS + 1;
            END IF;
          END LOOP;

          RAISE_APPLICATION_ERROR(-20000, 'INFER cannot safely analyze QUERY_TEXT: unterminated COLUMNS clause.');
        END IF;
      ELSE
        L_POS := L_POS + 1;
      END IF;
    END LOOP;

    RETURN NULL;
  END EXTRACT_COLUMNS_LIST;

  -- Find the alias emitted by vertex_id(vertex), which identifies the target
  -- cursor column for a property mapping.
  FUNCTION FIND_VERTEX_ID_ALIAS(
    P_QUERY VARCHAR2,
    P_VERTEX_NAME VARCHAR2
  ) RETURN VARCHAR2 IS
    L_PATTERN VARCHAR2(M_VCSIZ_4K);
  BEGIN
    L_PATTERN := 'vertex_id[[:space:]]*\([[:space:]]*' || P_VERTEX_NAME ||
                 '[[:space:]]*\)[[:space:]]+AS[[:space:]]+("[^"]+"|[[:alpha:]_][[:alnum:]_$#]*)';

    RETURN NORMALIZE_ALIAS(REGEXP_SUBSTR(P_QUERY, L_PATTERN, 1, 1, 'in', 1));
  END FIND_VERTEX_ID_ALIAS;

  -- TAB_REC describes the final outer SELECT result, so these positions follow
  -- the outer SELECT list rather than the inner GRAPH_TABLE COLUMNS order.
  FUNCTION FIND_COLUMN_POSITION(
    P_ALIAS VARCHAR2,
    P_ALLOW_MISSING BOOLEAN DEFAULT FALSE
  ) RETURN PLS_INTEGER IS
    L_MATCH_POS PLS_INTEGER := NULL;
    L_MATCH_COUNT PLS_INTEGER := 0;
  BEGIN
    FOR POS IN 1 .. L_COLS LOOP
      IF TAB_REC(POS).COL_NAME = P_ALIAS THEN
        L_MATCH_POS := POS;
        L_MATCH_COUNT := L_MATCH_COUNT + 1;
      END IF;
    END LOOP;

    IF L_MATCH_COUNT > 0 THEN
      IF L_MATCH_COUNT = 1 THEN
        RETURN L_MATCH_POS;
      END IF;

      RAISE_APPLICATION_ERROR(-20000, 'Failed to infer DBMS_OGA gvt_config: projected column alias "' || P_ALIAS || '" is ambiguous in the cursor result.');
    END IF;

    FOR POS IN 1 .. L_COLS LOOP
      IF UPPER(TAB_REC(POS).COL_NAME) = UPPER(P_ALIAS) THEN
        L_MATCH_POS := POS;
        L_MATCH_COUNT := L_MATCH_COUNT + 1;
      END IF;
    END LOOP;

    IF L_MATCH_COUNT = 1 THEN
      RETURN L_MATCH_POS;
    ELSIF L_MATCH_COUNT = 0 THEN
      IF P_ALLOW_MISSING THEN
        RETURN NULL;
      END IF;

      RAISE_APPLICATION_ERROR(-20000, 'Failed to infer DBMS_OGA gvt_config: projected column alias "' || P_ALIAS || '" was not found in the cursor result.');
    ELSE
      RAISE_APPLICATION_ERROR(-20000, 'Failed to infer DBMS_OGA gvt_config: projected column alias "' || P_ALIAS || '" is ambiguous in the cursor result.');
    END IF;
  END FIND_COLUMN_POSITION;

  FUNCTION INFER_DBMS_OGA_GVT_CONFIG(P_MATCH_QUERY VARCHAR2) RETURN CLOB IS
    L_CONFIG_OBJ JSON_OBJECT_T := JSON_OBJECT_T();
    L_MAPPINGS JSON_ARRAY_T := JSON_ARRAY_T();
    L_MAPPING_OBJ JSON_OBJECT_T;
    L_MATCH_QUERY VARCHAR2(32767) := P_MATCH_QUERY;
    L_OUTPUT_NAME VARCHAR2(M_VCSIZ_4K);
    L_OUTPUT_ALIAS VARCHAR2(M_VCSIZ_4K);
    L_VERTEX_NAME VARCHAR2(M_VCSIZ_4K);
    L_VERTEX_ID_ALIAS VARCHAR2(M_VCSIZ_4K);
    L_PROPERTY_NAME VARCHAR2(M_VCSIZ_4K) := NULL;
    L_SOURCE_POS PLS_INTEGER;
    L_TARGET_POS PLS_INTEGER;
    L_OUTPUT_PATTERN VARCHAR2(M_VCSIZ_4K);
    L_OUTPUT_PROJECTION VARCHAR2(M_VCSIZ_4K);
    L_PROPERTY_INDEX PLS_INTEGER := 1;
    L_COLUMN_INDEX PLS_INTEGER;
    L_OUTPUT_DOT_POSITION PLS_INTEGER;
    L_OUTPUT_AS_POSITION PLS_INTEGER;
    L_MAPPING_COUNT PLS_INTEGER := 0;
    L_SEEN_VERTEX_NAMES VERTEX_NAME_TAB;
    L_SEEN_VERTEX_COUNT PLS_INTEGER := 0;
    L_OUTER_SELECT_LIST VARCHAR2(32767) := EXTRACT_OUTER_SELECT_LIST(L_MATCH_QUERY);
    L_COLUMNS_LIST VARCHAR2(32767) := EXTRACT_COLUMNS_LIST(L_MATCH_QUERY);
    L_FINAL_OUTPUT_ALIAS VARCHAR2(M_VCSIZ_4K);
    L_FINAL_VERTEX_ID_ALIAS VARCHAR2(M_VCSIZ_4K);

    -- Keep the first direct projection for a vertex/property pair; repeated
    -- projections do not create duplicate mappings.
    FUNCTION HAS_SEEN_VERTEX(P_VERTEX_NAME VARCHAR2) RETURN BOOLEAN IS
    BEGIN
      FOR I IN 1 .. L_SEEN_VERTEX_COUNT LOOP
        IF UPPER(L_SEEN_VERTEX_NAMES(I)) = UPPER(P_VERTEX_NAME) THEN
          RETURN TRUE;
        END IF;
      END LOOP;

      RETURN FALSE;
    END HAS_SEEN_VERTEX;

    -- Distinguish an omitted projection from one that was renamed or
    -- transformed in the outer SELECT and therefore cannot be inferred safely.
    FUNCTION OUTER_SELECT_REFERENCES_ALIAS(P_ALIAS VARCHAR2) RETURN BOOLEAN IS
      L_SELECT_SEARCH_TEXT VARCHAR2(32767);
    BEGIN
      IF L_OUTER_SELECT_LIST IS NULL THEN
        RETURN FALSE;
      END IF;

      L_SELECT_SEARCH_TEXT := UPPER(REGEXP_REPLACE(L_OUTER_SELECT_LIST, '[^[:alnum:]_$#]', ' '));
      RETURN INSTR(' ' || L_SELECT_SEARCH_TEXT || ' ', ' ' || UPPER(P_ALIAS) || ' ') > 0;
    END OUTER_SELECT_REFERENCES_ALIAS;

    -- Return one top-level comma-separated SELECT item without splitting nested
    -- function calls or quoted identifiers.
    FUNCTION SELECT_ITEM_AT(
      P_SELECT_LIST VARCHAR2,
      P_ITEM_INDEX PLS_INTEGER
    ) RETURN VARCHAR2 IS
      L_POS PLS_INTEGER := 1;
      L_START_POS PLS_INTEGER := 1;
      L_ITEM_INDEX PLS_INTEGER := 1;
      L_DEPTH PLS_INTEGER := 0;
      L_LENGTH PLS_INTEGER := LENGTH(P_SELECT_LIST);
    BEGIN
      WHILE L_POS <= L_LENGTH LOOP
        IF SUBSTR(P_SELECT_LIST, L_POS, 1) = '"' THEN
          L_POS := QUOTED_IDENTIFIER_END(P_SELECT_LIST, L_POS) + 1;
        ELSIF SUBSTR(P_SELECT_LIST, L_POS, 1) = '(' THEN
          L_DEPTH := L_DEPTH + 1;
          L_POS := L_POS + 1;
        ELSIF SUBSTR(P_SELECT_LIST, L_POS, 1) = ')' THEN
          L_DEPTH := L_DEPTH - 1;
          IF L_DEPTH < 0 THEN
            RETURN NULL;
          END IF;
          L_POS := L_POS + 1;
        ELSIF SUBSTR(P_SELECT_LIST, L_POS, 1) = ',' AND L_DEPTH = 0 THEN
          IF L_ITEM_INDEX = P_ITEM_INDEX THEN
            RETURN TRIM(SUBSTR(P_SELECT_LIST, L_START_POS, L_POS - L_START_POS));
          END IF;

          L_ITEM_INDEX := L_ITEM_INDEX + 1;
          L_START_POS := L_POS + 1;
          L_POS := L_POS + 1;
        ELSE
          L_POS := L_POS + 1;
        END IF;
      END LOOP;

      IF L_ITEM_INDEX = P_ITEM_INDEX THEN
        RETURN TRIM(SUBSTR(P_SELECT_LIST, L_START_POS));
      END IF;

      RETURN NULL;
    END SELECT_ITEM_AT;

    -- Detect a property reference that is wrapped in an expression. AUTO
    -- inference supports only direct projections of DBMS_OGA output values.
    FUNCTION HAS_OUTPUT_VALUE_EXPRESSION(P_OUTPUT_NAME VARCHAR2) RETURN BOOLEAN IS
      L_ITEM VARCHAR2(32767);
      L_SEARCH_ITEM VARCHAR2(32767);
      L_REFERENCE_PATTERN VARCHAR2(M_VCSIZ_4K);
      L_DIRECT_PATTERN VARCHAR2(M_VCSIZ_4K);
      L_ITEM_INDEX PLS_INTEGER := 1;
    BEGIN
      IF L_COLUMNS_LIST IS NULL THEN
        RETURN FALSE;
      END IF;

      L_REFERENCE_PATTERN := '([[:alpha:]_][[:alnum:]_$#]*)[[:space:]]*\.[[:space:]]*' ||
                             P_OUTPUT_NAME ||
                             '([^[:alnum:]_$#]|$)';
      L_DIRECT_PATTERN := '^[[:space:]]*[[:alpha:]_][[:alnum:]_$#]*[[:space:]]*\.[[:space:]]*' ||
                          P_OUTPUT_NAME ||
                          '([[:space:]]+(AS[[:space:]]+)?("[^"]+"|[[:alpha:]_][[:alnum:]_$#]*))?[[:space:]]*$';

      LOOP
        L_ITEM := SELECT_ITEM_AT(L_COLUMNS_LIST, L_ITEM_INDEX);
        EXIT WHEN L_ITEM IS NULL;

        L_SEARCH_ITEM := REGEXP_REPLACE(L_ITEM, '"[^"]*"', ' ');
        IF REGEXP_LIKE(L_SEARCH_ITEM, L_REFERENCE_PATTERN, 'in')
          AND NOT REGEXP_LIKE(L_ITEM, L_DIRECT_PATTERN, 'in') THEN
          RETURN TRUE;
        END IF;

        L_ITEM_INDEX := L_ITEM_INDEX + 1;
      END LOOP;

      RETURN FALSE;
    END HAS_OUTPUT_VALUE_EXPRESSION;

    -- Parse a simple outer projection such as v_rank or v_rank AS rank_alias.
    -- Complex expressions intentionally return FALSE.
    FUNCTION PARSE_DIRECT_OUTER_ITEM(
      P_ITEM VARCHAR2,
      P_SOURCE OUT VARCHAR2,
      P_ALIAS OUT VARCHAR2
    ) RETURN BOOLEAN IS
      L_ITEM VARCHAR2(32767) := TRIM(P_ITEM);
      L_REST VARCHAR2(32767);
      L_TOKEN VARCHAR2(M_VCSIZ_4K);
      L_TOKEN_REST VARCHAR2(32767);
      L_END_POSITION PLS_INTEGER;
      L_SPACE_POSITION PLS_INTEGER;

      -- Parse one identifier token and return the unconsumed suffix.
      FUNCTION PARSE_TOKEN(
        P_TEXT VARCHAR2,
        P_TOKEN OUT VARCHAR2,
        P_REST OUT VARCHAR2
      ) RETURN BOOLEAN IS
        L_TEXT VARCHAR2(32767) := TRIM(P_TEXT);
      BEGIN
        IF L_TEXT IS NULL THEN
          RETURN FALSE;
        END IF;

        IF SUBSTR(L_TEXT, 1, 1) = '"' THEN
          L_END_POSITION := QUOTED_IDENTIFIER_END(L_TEXT, 1);
          P_TOKEN := SUBSTR(L_TEXT, 1, L_END_POSITION);
          P_REST := TRIM(SUBSTR(L_TEXT, L_END_POSITION + 1));
          RETURN TRUE;
        END IF;

        L_SPACE_POSITION := INSTR(L_TEXT, ' ');
        IF L_SPACE_POSITION = 0 THEN
          P_TOKEN := L_TEXT;
          P_REST := NULL;
        ELSE
          P_TOKEN := SUBSTR(L_TEXT, 1, L_SPACE_POSITION - 1);
          P_REST := TRIM(SUBSTR(L_TEXT, L_SPACE_POSITION + 1));
        END IF;

        RETURN REGEXP_LIKE(P_TOKEN, '^[[:alpha:]_][[:alnum:]_$#]*$', 'in');
      END PARSE_TOKEN;
    BEGIN
      IF NOT PARSE_TOKEN(L_ITEM, L_TOKEN, L_TOKEN_REST) THEN
        RETURN FALSE;
      END IF;
      P_SOURCE := NORMALIZE_ALIAS(L_TOKEN);
      L_REST := L_TOKEN_REST;

      IF L_REST IS NULL THEN
        P_ALIAS := P_SOURCE;
        RETURN TRUE;
      END IF;

      IF UPPER(SUBSTR(L_REST, 1, 2)) = 'AS'
        AND (LENGTH(L_REST) = 2 OR SUBSTR(L_REST, 3, 1) = ' ') THEN
        L_REST := TRIM(SUBSTR(L_REST, 3));
      END IF;

      IF NOT PARSE_TOKEN(L_REST, L_TOKEN, L_TOKEN_REST)
        OR L_TOKEN_REST IS NOT NULL THEN
        RETURN FALSE;
      END IF;

      P_ALIAS := NORMALIZE_ALIAS(L_TOKEN);
      RETURN TRUE;
    END PARSE_DIRECT_OUTER_ITEM;

    -- Resolve an inner GRAPH_TABLE alias to the alias and ordinal exposed by
    -- the final outer SELECT, including SELECT * and simple renames.
    FUNCTION FIND_OUTER_PROJECTION_ALIAS(P_SOURCE_ALIAS VARCHAR2) RETURN VARCHAR2 IS
      L_ITEM VARCHAR2(32767);
      L_ITEM_TRIMMED VARCHAR2(32767);
      L_REST VARCHAR2(32767);
      L_EXPECTED_SOURCE VARCHAR2(M_VCSIZ_4K);
      L_EXPECTED_QUOTED_SOURCE VARCHAR2(M_VCSIZ_4K);
      L_SOURCE_LENGTH PLS_INTEGER;
      L_PROJECTED_SOURCE VARCHAR2(M_VCSIZ_4K);
      L_PROJECTED_ALIAS VARCHAR2(M_VCSIZ_4K);
      L_ITEM_INDEX PLS_INTEGER := 1;
    BEGIN
      IF L_OUTER_SELECT_LIST IS NULL OR TRIM(L_OUTER_SELECT_LIST) = '*' THEN
        RETURN P_SOURCE_ALIAS;
      END IF;

      LOOP
        L_ITEM := SELECT_ITEM_AT(L_OUTER_SELECT_LIST, L_ITEM_INDEX);
        EXIT WHEN L_ITEM IS NULL;

        IF PARSE_DIRECT_OUTER_ITEM(L_ITEM, L_PROJECTED_SOURCE, L_PROJECTED_ALIAS)
          AND L_PROJECTED_SOURCE = NORMALIZE_ALIAS(P_SOURCE_ALIAS) THEN
          RETURN TAB_REC(L_ITEM_INDEX).COL_NAME;
        END IF;

        L_ITEM_TRIMMED := TRIM(L_ITEM);
        L_EXPECTED_SOURCE := UPPER(NORMALIZE_ALIAS(P_SOURCE_ALIAS));
        L_EXPECTED_QUOTED_SOURCE := '"' || L_EXPECTED_SOURCE || '"';

        IF SUBSTR(UPPER(L_ITEM_TRIMMED), 1, LENGTH(L_EXPECTED_QUOTED_SOURCE)) = L_EXPECTED_QUOTED_SOURCE THEN
          L_REST := TRIM(SUBSTR(L_ITEM_TRIMMED, LENGTH(L_EXPECTED_QUOTED_SOURCE) + 1));
        ELSE
          L_SOURCE_LENGTH := LENGTH(L_EXPECTED_SOURCE);
          IF SUBSTR(UPPER(L_ITEM_TRIMMED), 1, L_SOURCE_LENGTH) != L_EXPECTED_SOURCE
            OR (LENGTH(L_ITEM_TRIMMED) > L_SOURCE_LENGTH
              AND SUBSTR(L_ITEM_TRIMMED, L_SOURCE_LENGTH + 1, 1) != ' ') THEN
            L_REST := NULL;
          ELSE
            L_REST := TRIM(SUBSTR(L_ITEM_TRIMMED, L_SOURCE_LENGTH + 1));
          END IF;
        END IF;

        IF L_REST IS NOT NULL THEN
          IF UPPER(SUBSTR(L_REST, 1, 2)) = 'AS'
            AND (LENGTH(L_REST) = 2 OR SUBSTR(L_REST, 3, 1) = ' ') THEN
            L_REST := TRIM(SUBSTR(L_REST, 3));
          END IF;

          IF REGEXP_LIKE(L_REST, '^[[:alpha:]_][[:alnum:]_$#]*$', 'in') THEN
            RETURN TAB_REC(L_ITEM_INDEX).COL_NAME;
          ELSIF SUBSTR(L_REST, 1, 1) = '"' THEN
            L_SOURCE_LENGTH := QUOTED_IDENTIFIER_END(L_REST, 1);
            IF TRIM(SUBSTR(L_REST, L_SOURCE_LENGTH + 1)) IS NULL THEN
              RETURN TAB_REC(L_ITEM_INDEX).COL_NAME;
            END IF;
          END IF;
        ELSIF UPPER(L_ITEM_TRIMMED) = L_EXPECTED_QUOTED_SOURCE
          OR UPPER(L_ITEM_TRIMMED) = L_EXPECTED_SOURCE THEN
          RETURN TAB_REC(L_ITEM_INDEX).COL_NAME;
        END IF;

        L_ITEM_INDEX := L_ITEM_INDEX + 1;
      END LOOP;

      RETURN NULL;
    END FIND_OUTER_PROJECTION_ALIAS;

    -- Verify that the final outer SELECT projects at least one element ID;
    -- without one, no property-to-element mapping can be rendered.
    FUNCTION HAS_PROJECTED_ELEMENT_ID_COLUMN RETURN BOOLEAN IS
      L_ITEM VARCHAR2(32767);
      L_SOURCE_ALIAS VARCHAR2(M_VCSIZ_4K);
      L_OUTER_ALIAS VARCHAR2(M_VCSIZ_4K);
      L_ALIAS_UPPER VARCHAR2(M_VCSIZ_4K);
      L_ITEM_INDEX PLS_INTEGER := 1;

      FUNCTION QUERY_HAS_ELEMENT_ID_ALIAS(P_ALIAS VARCHAR2) RETURN BOOLEAN IS
      BEGIN
        L_ALIAS_UPPER := UPPER(P_ALIAS);
        RETURN INSTR(UPPER(L_MATCH_QUERY), ' AS "' || L_ALIAS_UPPER || '"') > 0
          OR INSTR(UPPER(L_MATCH_QUERY), ' AS ' || L_ALIAS_UPPER || ' ') > 0
          OR INSTR(UPPER(L_MATCH_QUERY), ' AS ' || L_ALIAS_UPPER || ',') > 0
          OR INSTR(UPPER(L_MATCH_QUERY), ' AS ' || L_ALIAS_UPPER || ')') > 0;
      END QUERY_HAS_ELEMENT_ID_ALIAS;
    BEGIN
      IF L_OUTER_SELECT_LIST IS NULL OR TRIM(L_OUTER_SELECT_LIST) = '*' THEN
        RETURN REGEXP_LIKE(
          L_MATCH_QUERY,
          '(vertex_id|edge_id)[[:space:]]*\([[:space:]]*[^)]*[[:space:]]*\)[[:space:]]+AS[[:space:]]+("[^"]+"|[[:alpha:]_][[:alnum:]_$#]*)',
          'in'
        );
      END IF;

      LOOP
        L_ITEM := SELECT_ITEM_AT(L_OUTER_SELECT_LIST, L_ITEM_INDEX);
        EXIT WHEN L_ITEM IS NULL;

        IF PARSE_DIRECT_OUTER_ITEM(L_ITEM, L_SOURCE_ALIAS, L_OUTER_ALIAS)
          AND QUERY_HAS_ELEMENT_ID_ALIAS(L_SOURCE_ALIAS) THEN
          RETURN TRUE;
        END IF;

        L_ITEM_INDEX := L_ITEM_INDEX + 1;
      END LOOP;

      RETURN FALSE;
    END HAS_PROJECTED_ELEMENT_ID_COLUMN;
  BEGIN
    -- Find the first supported PROPERTY(VERTEX OUTPUT ...) name and map each
    -- direct output projection to the matching vertex_id projection.
    IF NOT HAS_PROJECTED_ELEMENT_ID_COLUMN THEN
      RAISE E_MISSING_ELEMENT_ID;
    END IF;

    LOOP
      L_OUTPUT_NAME := NORMALIZE_ALIAS(REGEXP_SUBSTR(
        L_MATCH_QUERY,
        'PROPERTY[[:space:]]*\([[:space:]]*VERTEX[[:space:]]+OUTPUT[[:space:]]+("[^"]+"|[[:alpha:]_][[:alnum:]_$#]*)',
        1,
        L_PROPERTY_INDEX,
        'in',
        1
      ));

      EXIT WHEN L_OUTPUT_NAME IS NULL;

      IF L_PROPERTY_NAME IS NULL THEN
        L_PROPERTY_NAME := L_OUTPUT_NAME;
      ELSIF L_PROPERTY_NAME != L_OUTPUT_NAME THEN
        RAISE_APPLICATION_ERROR(-20000, 'Failed to infer DBMS_OGA gvt_config: only one distinct PROPERTY(VERTEX OUTPUT ...) name is supported.');
      END IF;

      IF HAS_OUTPUT_VALUE_EXPRESSION(L_OUTPUT_NAME) THEN
        -- Unsupported mappings are errors on the strict graph-algorithm path.
        RAISE_APPLICATION_ERROR(
          -20000,
          'Failed to infer DBMS_OGA gvt_config: output property ' || L_OUTPUT_NAME ||
          ' must use a direct projection; value expressions are not supported.'
        );
      END IF;

      L_OUTPUT_PATTERN := '([[:alpha:]_][[:alnum:]_$#]*)[[:space:]]*\.[[:space:]]*' ||
                          L_OUTPUT_NAME ||
                          '([[:space:]]+AS[[:space:]]+("[^"]+"|[[:alpha:]_][[:alnum:]_$#]*)|[[:space:]]*[,)])';
      L_COLUMN_INDEX := 1;

      -- Each matching projection contributes one source/property ordinal and
      -- one target/element-ID ordinal to the generated JSON configuration.
      LOOP
        L_OUTPUT_PROJECTION := REGEXP_SUBSTR(
          L_MATCH_QUERY,
          L_OUTPUT_PATTERN,
          1,
          L_COLUMN_INDEX,
          'in'
        );
        EXIT WHEN L_OUTPUT_PROJECTION IS NULL;

        L_OUTPUT_DOT_POSITION := INSTR(L_OUTPUT_PROJECTION, '.');
        L_VERTEX_NAME := TRIM(SUBSTR(L_OUTPUT_PROJECTION, 1, L_OUTPUT_DOT_POSITION - 1));

        IF NOT HAS_SEEN_VERTEX(L_VERTEX_NAME) THEN
          L_OUTPUT_AS_POSITION := INSTR(UPPER(L_OUTPUT_PROJECTION), ' AS ');
          IF L_OUTPUT_AS_POSITION > 0 THEN
            L_OUTPUT_ALIAS := NORMALIZE_ALIAS(TRIM(SUBSTR(L_OUTPUT_PROJECTION, L_OUTPUT_AS_POSITION + 4)));
          ELSE
            L_OUTPUT_ALIAS := L_OUTPUT_NAME;
          END IF;

          L_VERTEX_ID_ALIAS := FIND_VERTEX_ID_ALIAS(L_MATCH_QUERY, L_VERTEX_NAME);
          IF L_VERTEX_ID_ALIAS IS NOT NULL THEN
            L_FINAL_OUTPUT_ALIAS := FIND_OUTER_PROJECTION_ALIAS(L_OUTPUT_ALIAS);
            L_FINAL_VERTEX_ID_ALIAS := FIND_OUTER_PROJECTION_ALIAS(L_VERTEX_ID_ALIAS);
            L_SOURCE_POS := FIND_COLUMN_POSITION(L_FINAL_OUTPUT_ALIAS, TRUE);
            L_TARGET_POS := FIND_COLUMN_POSITION(L_FINAL_VERTEX_ID_ALIAS, TRUE);

            IF L_SOURCE_POS IS NULL OR L_TARGET_POS IS NULL THEN
              IF (L_SOURCE_POS IS NULL AND OUTER_SELECT_REFERENCES_ALIAS(L_OUTPUT_ALIAS))
                OR (L_TARGET_POS IS NULL AND OUTER_SELECT_REFERENCES_ALIAS(L_VERTEX_ID_ALIAS)) THEN
                RAISE_APPLICATION_ERROR(
                  -20000,
                  'Failed to infer DBMS_OGA gvt_config: outer SELECT projection for ' ||
                  L_VERTEX_NAME || '.' || L_OUTPUT_NAME ||
                  ' was renamed, transformed, or is ambiguous.'
                );
              END IF;
            ELSE
              L_MAPPING_OBJ := JSON_OBJECT_T();
              L_MAPPING_OBJ.PUT('elementIdColumnIndex', L_TARGET_POS);
              L_MAPPING_OBJ.PUT('propertyColumnIndex', L_SOURCE_POS);
              L_MAPPINGS.APPEND(L_MAPPING_OBJ);
              L_MAPPING_COUNT := L_MAPPING_COUNT + 1;
              L_SEEN_VERTEX_COUNT := L_SEEN_VERTEX_COUNT + 1;
              L_SEEN_VERTEX_NAMES(L_SEEN_VERTEX_COUNT) := L_VERTEX_NAME;
            END IF;
          END IF;
        END IF;

        L_COLUMN_INDEX := L_COLUMN_INDEX + 1;
      END LOOP;

      L_PROPERTY_INDEX := L_PROPERTY_INDEX + 1;
    END LOOP;

    IF L_MAPPING_COUNT = 0 THEN
      RAISE_APPLICATION_ERROR(-20000, C_GVT_CONFIG_INFERENCE_MESSAGE);
    END IF;

    L_CONFIG_OBJ.PUT('propertyName', L_PROPERTY_NAME);
    L_CONFIG_OBJ.PUT('mappings', L_MAPPINGS);
    RETURN L_CONFIG_OBJ.TO_CLOB();
  EXCEPTION
    WHEN E_MISSING_ELEMENT_ID THEN
      RAISE_APPLICATION_ERROR(-20000, C_MISSING_ELEMENT_ID_MESSAGE);
    WHEN OTHERS THEN
      RAISE;
  END INFER_DBMS_OGA_GVT_CONFIG;

BEGIN
  -- Use the live cursor description to get actual final-result column positions.
  L_MATCH_QUERY := NORMALIZED_QUERY_TEXT;

  SYS.DBMS_SQL.DESCRIBE_COLUMNS2(
    C => CURS_ID,
    COL_CNT => L_COLS,
    DESC_T => TAB_REC
  );

  L_GVT_CONFIG_TEXT := INFER_DBMS_OGA_GVT_CONFIG(L_MATCH_QUERY);
  RETURN L_GVT_CONFIG_TEXT;
END ORA_SQLGRAPH_INFER_GVT_CONFIG_NORMALIZED;
/
