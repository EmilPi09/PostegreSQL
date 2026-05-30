DROP TABLE IF EXISTS 
    customer_debts, credit_limits, stock_register, stock_movements,
    document_lines, documents, products, warehouses, organizations, units,
	
    attendance, class_schedule, study_plans,
    grade_sheet_teachers, grade_sheet_students, grade_sheets,
    subjects, teachers, students, schools, cities,
    study_groups, departments, institutes_faculties, universities
CASCADE;

CREATE OR REPLACE FUNCTION gen_primary_key_simple(p_table_name TEXT)
RETURNS TEXT AS $$
DECLARE
    v_table_oid OID;
    v_next_val BIGINT;
    v_base62 TEXT := '';
    v_temp BIGINT;
    v_remainder INTEGER;
    base62_chars TEXT := '0123456789ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz';
BEGIN
    SELECT oid INTO v_table_oid
    FROM pg_class 
    WHERE relname = LOWER(p_table_name) 
      AND relkind = 'r';

    IF v_table_oid IS NULL THEN
        RAISE EXCEPTION 'Table not found: %', p_table_name;
    END IF;

    EXECUTE format('SELECT nextval(%L)', p_table_name || '_id_seq') INTO v_next_val;

    IF v_next_val IS NULL THEN
        RAISE EXCEPTION 'Sequence returned NULL for table: %', p_table_name;
    END IF;

    v_temp := v_next_val;
    IF v_temp = 0 THEN
        v_base62 := '00000';
    ELSE
        WHILE v_temp > 0 LOOP
            v_remainder := v_temp % 62;
            v_base62 := substring(base62_chars FROM v_remainder + 1 FOR 1) || v_base62;
            v_temp := v_temp / 62;
        END LOOP;
        v_base62 := lpad(v_base62, 5, '0');
    END IF;

    RETURN v_table_oid::TEXT || '!' || v_base62;
END;
$$ LANGUAGE plpgsql;

CREATE SEQUENCE IF NOT EXISTS universities_id_seq;
CREATE SEQUENCE IF NOT EXISTS institutes_faculties_id_seq;
CREATE SEQUENCE IF NOT EXISTS departments_id_seq;
CREATE SEQUENCE IF NOT EXISTS study_groups_id_seq;
CREATE SEQUENCE IF NOT EXISTS cities_id_seq;
CREATE SEQUENCE IF NOT EXISTS schools_id_seq;
CREATE SEQUENCE IF NOT EXISTS students_id_seq;
CREATE SEQUENCE IF NOT EXISTS teachers_id_seq;
CREATE SEQUENCE IF NOT EXISTS subjects_id_seq;
CREATE SEQUENCE IF NOT EXISTS grade_sheets_id_seq;
CREATE SEQUENCE IF NOT EXISTS grade_sheet_students_id_seq;
CREATE SEQUENCE IF NOT EXISTS grade_sheet_teachers_id_seq;
CREATE SEQUENCE IF NOT EXISTS study_plans_id_seq;
CREATE SEQUENCE IF NOT EXISTS class_schedule_id_seq;
CREATE SEQUENCE IF NOT EXISTS attendance_id_seq;

CREATE TABLE universities (
    university_id VARCHAR PRIMARY KEY DEFAULT gen_primary_key_simple('universities'),
    university_name VARCHAR NOT NULL
);

CREATE TABLE institutes_faculties (
    institute_id VARCHAR PRIMARY KEY DEFAULT gen_primary_key_simple('institutes_faculties'),
    institute_name VARCHAR NOT NULL,
    university_id VARCHAR REFERENCES universities(university_id)
);

CREATE TABLE departments (
    department_id VARCHAR PRIMARY KEY DEFAULT gen_primary_key_simple('departments'),
    department_name VARCHAR NOT NULL,
    institute_id VARCHAR REFERENCES institutes_faculties(institute_id)
);

CREATE TABLE study_groups (
    group_id VARCHAR PRIMARY KEY DEFAULT gen_primary_key_simple('study_groups'),
    group_name VARCHAR NOT NULL,
    institute_id VARCHAR REFERENCES institutes_faculties(institute_id),
    course INTEGER,
    study_form VARCHAR
);

CREATE TABLE cities (
    city_id VARCHAR PRIMARY KEY DEFAULT gen_primary_key_simple('cities'),
    city_name VARCHAR NOT NULL
);

CREATE TABLE schools (
    school_id VARCHAR PRIMARY KEY DEFAULT gen_primary_key_simple('schools'),
    school_name VARCHAR NOT NULL,
    city_id VARCHAR REFERENCES cities(city_id)
);

CREATE TABLE students (
    student_id VARCHAR PRIMARY KEY DEFAULT gen_primary_key_simple('students'),
    last_name VARCHAR NOT NULL,
    first_name VARCHAR NOT NULL,
    middle_name VARCHAR,
    list_number INTEGER,
    group_id VARCHAR REFERENCES study_groups(group_id),
    city_id VARCHAR REFERENCES cities(city_id),
    school_id VARCHAR REFERENCES schools(school_id),
    enrollment_year INTEGER,
    inn VARCHAR NOT NULL,
    snils VARCHAR NOT NULL
);

CREATE TABLE teachers (
    teacher_id VARCHAR PRIMARY KEY DEFAULT gen_primary_key_simple('teachers'),
    last_name VARCHAR NOT NULL,
    first_name VARCHAR NOT NULL,
    middle_name VARCHAR,
    department_id VARCHAR REFERENCES departments(department_id),
    academic_degree VARCHAR
);

CREATE TABLE subjects (
    subject_id VARCHAR PRIMARY KEY DEFAULT gen_primary_key_simple('subjects'),
    subject_name VARCHAR NOT NULL,
    department_id VARCHAR REFERENCES departments(department_id),
    control_form VARCHAR
);

CREATE TABLE grade_sheets (
    sheet_id VARCHAR PRIMARY KEY DEFAULT gen_primary_key_simple('grade_sheets'),
    sheet_number VARCHAR NOT NULL,
    university_id VARCHAR REFERENCES universities(university_id),
    institute_id VARCHAR REFERENCES institutes_faculties(institute_id),
    department_id VARCHAR REFERENCES departments(department_id),
    group_id VARCHAR REFERENCES study_groups(group_id),
    subject_id VARCHAR REFERENCES subjects(subject_id),
    teacher_id VARCHAR REFERENCES teachers(teacher_id),
    academic_year VARCHAR,
    course INTEGER,
    semester INTEGER,
    study_form VARCHAR,
    control_form VARCHAR,
    conduct_date DATE,
    status VARCHAR,
    creation_date DATE
);

CREATE TABLE grade_sheet_students (
    record_id VARCHAR PRIMARY KEY DEFAULT gen_primary_key_simple('grade_sheet_students'),
    sheet_id VARCHAR REFERENCES grade_sheets(sheet_id),
    student_id VARCHAR REFERENCES students(student_id),
    semester_points INTEGER,
    test_points INTEGER,
    rating_indicator INTEGER,
    final_grade VARCHAR,
    teacher_signature BOOLEAN
);

CREATE TABLE grade_sheet_teachers (
    sheet_teacher_id VARCHAR PRIMARY KEY DEFAULT gen_primary_key_simple('grade_sheet_teachers'),
    sheet_id VARCHAR REFERENCES grade_sheets(sheet_id),
    teacher_id VARCHAR REFERENCES teachers(teacher_id)
);

CREATE TABLE study_plans (
    plan_id VARCHAR PRIMARY KEY DEFAULT gen_primary_key_simple('study_plans'),
    subject_id VARCHAR REFERENCES subjects(subject_id),
    group_id VARCHAR REFERENCES study_groups(group_id),
    semester_number INTEGER,
    academic_year VARCHAR,
    total_hours INTEGER,
    created_at TIMESTAMP
);

CREATE TABLE class_schedule (
    schedule_id VARCHAR PRIMARY KEY DEFAULT gen_primary_key_simple('class_schedule'),
    subject_id VARCHAR REFERENCES subjects(subject_id),
    group_id VARCHAR REFERENCES study_groups(group_id),
    teacher_id VARCHAR REFERENCES teachers(teacher_id),
    class_date DATE,
    class_type VARCHAR,
    created_at TIMESTAMP
);

CREATE TABLE attendance (
    attendance_id VARCHAR PRIMARY KEY DEFAULT gen_primary_key_simple('attendance'),
    student_id VARCHAR REFERENCES students(student_id),
    schedule_id VARCHAR REFERENCES class_schedule(schedule_id),
    attended BOOLEAN,
    created_at TIMESTAMP
);

CREATE OR REPLACE FUNCTION validate_inn(inn_text TEXT)
RETURNS BOOLEAN AS $$
DECLARE
    inn_arr INTEGER[];
    coeff1 INTEGER[] := ARRAY[2,4,10,3,5,9,4,6,8];
    coeff10 INTEGER[] := ARRAY[7,2,4,10,3,5,9,4,6,8];
    coeff11 INTEGER[] := ARRAY[3,7,2,4,10,3,5,9,4,6,8];
    sum1 INTEGER := 0;
    sum2 INTEGER := 0;
    cd1 INTEGER;
    cd2 INTEGER;
    i INTEGER;
BEGIN
    IF inn_text IS NULL OR trim(inn_text) = '' THEN RETURN FALSE; END IF;
    IF length(inn_text) NOT IN (10,12) THEN RETURN FALSE; END IF;
    IF inn_text !~ '^\d+$' THEN RETURN FALSE; END IF;
    IF inn_text ~ '^0+$' THEN RETURN FALSE; END IF;

    SELECT ARRAY_AGG(d::INTEGER) INTO inn_arr
    FROM regexp_split_to_table(inn_text, '') AS d;

    IF length(inn_text) = 10 THEN
        FOR i IN 1..9 LOOP
            sum1 := sum1 + inn_arr[i] * coeff1[i];
        END LOOP;
        cd1 := sum1 % 11;
        IF cd1 = 10 THEN cd1 := 0; END IF;
        RETURN cd1 = inn_arr[10];

    ELSIF length(inn_text) = 12 THEN
        FOR i IN 1..10 LOOP
            sum1 := sum1 + inn_arr[i] * coeff10[i];
        END LOOP;
        cd1 := sum1 % 11;
        IF cd1 = 10 THEN cd1 := 0; END IF;

        FOR i IN 1..11 LOOP
            sum2 := sum2 + inn_arr[i] * coeff11[i];
        END LOOP;
        cd2 := sum2 % 11;
        IF cd2 = 10 THEN cd2 := 0; END IF;

        RETURN cd1 = inn_arr[11] AND cd2 = inn_arr[12];
    END IF;

    RETURN FALSE;
END;
$$ LANGUAGE plpgsql;

CREATE OR REPLACE FUNCTION validate_snils(snils_text TEXT) RETURNS BOOLEAN AS $$
DECLARE
    clean_snils TEXT;
    sum_value INTEGER := 0;
    check_digit INTEGER;
    digit_chars TEXT[];
    counter INTEGER;
BEGIN
    IF snils_text IS NULL THEN RETURN TRUE; END IF;
    clean_snils := regexp_replace(snils_text, '[^0-9]', '', 'g');
    IF length(clean_snils) != 11 THEN RETURN FALSE; END IF;
    IF clean_snils ~ '^(\d)\1{10}$' THEN RETURN FALSE; END IF;

    digit_chars := string_to_array(clean_snils, NULL);
    FOR counter IN 1..9 LOOP
        sum_value := sum_value + (digit_chars[counter]::INTEGER) * (10 - counter);
    END LOOP;

    IF sum_value < 100 THEN check_digit := sum_value;
    ELSIF sum_value = 100 OR sum_value = 101 THEN check_digit := 0;
    ELSE
        check_digit := sum_value % 101;
        IF check_digit = 100 THEN check_digit := 0; END IF;
    END IF;

    RETURN check_digit = (digit_chars[10]::INTEGER * 10 + digit_chars[11]::INTEGER);
END; $$ LANGUAGE plpgsql;

CREATE OR REPLACE FUNCTION check_student_inn() RETURNS TRIGGER AS $$
BEGIN
    IF NEW.inn IS NOT NULL AND NOT validate_inn(NEW.inn) THEN
        RAISE EXCEPTION 'Неверный ИНН: %. ИНН должен содержать 10 или 12 цифр и иметь правильную контрольную сумму.', NEW.inn;
    END IF;
    RETURN NEW;
END; $$ LANGUAGE plpgsql;

CREATE OR REPLACE FUNCTION check_student_snils() RETURNS TRIGGER AS $$
BEGIN
    IF NEW.snils IS NOT NULL AND NOT validate_snils(NEW.snils) THEN
        RAISE EXCEPTION 'Неверный СНИЛС: %. СНИЛС должен содержать 11 цифр и иметь правильную контрольную сумму.', NEW.snils;
    END IF;
    RETURN NEW;
END; $$ LANGUAGE plpgsql;

DROP TRIGGER IF EXISTS trigger_validate_inn ON students;
DROP TRIGGER IF EXISTS trigger_validate_snils ON students;

CREATE TRIGGER trigger_validate_inn
    BEFORE INSERT OR UPDATE ON students
    FOR EACH ROW EXECUTE FUNCTION check_student_inn();

CREATE TRIGGER trigger_validate_snils
    BEFORE INSERT OR UPDATE ON students
    FOR EACH ROW EXECUTE FUNCTION check_student_snils();
	
CREATE OR REPLACE VIEW report_student_performance AS
SELECT 
    s.student_id,
    s.last_name || ' ' || s.first_name || COALESCE(' ' || LEFT(s.middle_name, 1) || '.', '') AS student_fio,
    COUNT(*) AS total_subjects,
    
    ROUND(AVG(gss.semester_points), 2) AS avg_semester_points,
    ROUND(AVG(gss.test_points), 2) AS avg_test_points,
    ROUND(AVG(gss.rating_indicator), 2) AS avg_rating,
    
    COUNT(*) FILTER (WHERE gss.final_grade = 'Отлично') AS excellent_count,
    COUNT(*) FILTER (WHERE gss.final_grade = 'Хорошо') AS good_count,
    COUNT(*) FILTER (WHERE gss.final_grade = 'Удовлетворительно') AS satisfactory_count,
    COUNT(*) FILTER (WHERE gss.final_grade = 'Неудовлетворительно') AS unsatisfactory_count,
    
    ROUND(100.0 * COUNT(*) FILTER (WHERE gss.final_grade = 'Отлично') / COUNT(*), 1) AS excellent_pct
FROM students s
JOIN grade_sheet_students gss ON s.student_id = gss.student_id
GROUP BY s.student_id, s.last_name, s.first_name, s.middle_name
ORDER BY s.last_name, s.first_name;

CREATE OR REPLACE VIEW report_subject_performance AS
SELECT 
    sub.subject_id,
    sub.subject_name,
    d.department_name AS department,
    COUNT(DISTINCT gss.student_id) AS students_count,
    COUNT(*) AS total_records,
    
    ROUND(AVG(gss.semester_points), 2) AS avg_semester_points,
    ROUND(AVG(gss.test_points), 2) AS avg_test_points,
    ROUND(AVG(gss.rating_indicator), 2) AS avg_rating,
    
    MODE() WITHIN GROUP (ORDER BY gss.final_grade) AS modal_final_grade,
    
    COUNT(*) FILTER (WHERE gss.final_grade = 'Отлично') AS excellent,
    COUNT(*) FILTER (WHERE gss.final_grade = 'Хорошо') AS good,
    COUNT(*) FILTER (WHERE gss.final_grade = 'Удовлетворительно') AS satisfactory,
    COUNT(*) FILTER (WHERE gss.final_grade = 'Неудовлетворительно') AS unsatisfactory
FROM subjects sub
JOIN grade_sheets gs ON sub.subject_id = gs.subject_id
JOIN grade_sheet_students gss ON gs.sheet_id = gss.sheet_id
JOIN departments d ON sub.department_id = d.department_id
GROUP BY sub.subject_id, sub.subject_name, d.department_name
ORDER BY sub.subject_name;

CREATE OR REPLACE VIEW report_teacher_performance AS
SELECT 
    t.teacher_id,
    t.last_name || ' ' || LEFT(t.first_name, 1) || '.' ||
        COALESCE(LEFT(t.middle_name, 1) || '.', '') AS teacher_fio,
    d.department_name,
    
    COUNT(DISTINCT sub.subject_id) AS subjects_taught,
    COUNT(DISTINCT gss.student_id) AS students_count,
    COUNT(*) AS total_records,
    
    ROUND(AVG(gss.semester_points), 2) AS avg_semester_points,
    ROUND(AVG(gss.test_points), 2) AS avg_test_points,
    ROUND(AVG(gss.rating_indicator), 2) AS avg_rating,
    
    MODE() WITHIN GROUP (ORDER BY gss.final_grade) AS modal_final_grade,
    
    COUNT(*) FILTER (WHERE gss.final_grade = 'Отлично') AS excellent,
    COUNT(*) FILTER (WHERE gss.final_grade = 'Хорошо') AS good,
    COUNT(*) FILTER (WHERE gss.final_grade = 'Удовлетворительно') AS satisfactory
FROM teachers t
JOIN grade_sheets gs ON t.teacher_id = gs.teacher_id
JOIN grade_sheet_students gss ON gs.sheet_id = gss.sheet_id
JOIN subjects sub ON gs.subject_id = sub.subject_id
JOIN departments d ON t.department_id = d.department_id
GROUP BY t.teacher_id, t.last_name, t.first_name, t.middle_name, d.department_name
ORDER BY t.last_name, t.first_name;

CREATE OR REPLACE VIEW report_department_performance AS
SELECT 
    d.department_id,
    d.department_name,
	 ifac.institute_name,
    
    COUNT(DISTINCT sub.subject_id) AS subjects_count,
    COUNT(DISTINCT t.teacher_id) AS teachers_count,
    COUNT(DISTINCT gss.student_id) AS students_count,
    COUNT(*) AS total_records,
    
    ROUND(AVG(gss.semester_points), 2) AS avg_semester_points,
    ROUND(AVG(gss.test_points), 2) AS avg_test_points,
    ROUND(AVG(gss.rating_indicator), 2) AS avg_rating,
    
    MODE() WITHIN GROUP (ORDER BY gss.final_grade) AS modal_final_grade,
    
    COUNT(*) FILTER (WHERE gss.final_grade = 'Отлично') AS excellent,
    COUNT(*) FILTER (WHERE gss.final_grade = 'Хорошо') AS good,
    COUNT(*) FILTER (WHERE gss.final_grade = 'Удовлетворительно') AS satisfactory
FROM departments d
JOIN institutes_faculties ifac ON d.institute_id = ifac.institute_id
JOIN subjects sub ON d.department_id = sub.department_id
JOIN grade_sheets gs ON sub.subject_id = gs.subject_id
JOIN grade_sheet_students gss ON gs.sheet_id = gss.sheet_id
LEFT JOIN teachers t ON gs.teacher_id = t.teacher_id
GROUP BY d.department_id, d.department_name, ifac.institute_name
ORDER BY d.department_name;

CREATE OR REPLACE VIEW report_city_performance AS
SELECT 
    c.city_id,
    c.city_name,
    
    COUNT(DISTINCT s.student_id) AS students_count,
    COUNT(*) AS total_records,
    
    ROUND(AVG(gss.semester_points), 2) AS avg_semester_points,
    ROUND(AVG(gss.test_points), 2) AS avg_test_points,
    ROUND(AVG(gss.rating_indicator), 2) AS avg_rating,
    
    MODE() WITHIN GROUP (ORDER BY gss.final_grade) AS modal_final_grade,
    
    COUNT(*) FILTER (WHERE gss.final_grade = 'Отлично') AS excellent,
    COUNT(*) FILTER (WHERE gss.final_grade = 'Хорошо') AS good
FROM cities c
JOIN students s ON c.city_id = s.city_id
JOIN grade_sheet_students gss ON s.student_id = gss.student_id
GROUP BY c.city_id, c.city_name
ORDER BY avg_rating DESC;

CREATE OR REPLACE VIEW report_school_performance AS
SELECT 
    sch.school_id,
    sch.school_name,
    c.city_name,
    
    COUNT(DISTINCT s.student_id) AS alumni_count,
    COUNT(*) AS total_records,
    
    ROUND(AVG(gss.semester_points), 2) AS avg_semester_points,
    ROUND(AVG(gss.test_points), 2) AS avg_test_points,
    ROUND(AVG(gss.rating_indicator), 2) AS avg_rating,
    
    MODE() WITHIN GROUP (ORDER BY gss.final_grade) AS modal_final_grade,
    
    COUNT(*) FILTER (WHERE gss.final_grade = 'Отлично') AS excellent,
    COUNT(*) FILTER (WHERE gss.final_grade = 'Хорошо') AS good
FROM schools sch
JOIN cities c ON sch.city_id = c.city_id
JOIN students s ON sch.school_id = s.school_id
JOIN grade_sheet_students gss ON s.student_id = gss.student_id
GROUP BY sch.school_id, sch.school_name, c.city_name
ORDER BY avg_rating DESC;

CREATE OR REPLACE FUNCTION get_student_grade_report(
    p_student_id VARCHAR DEFAULT NULL,
    p_start_date DATE DEFAULT NULL,
    p_end_date DATE DEFAULT NULL,
    p_academic_year VARCHAR DEFAULT NULL,
    p_semester INTEGER DEFAULT NULL
)
RETURNS TABLE (
    student_id VARCHAR,
    last_name VARCHAR,
    first_name VARCHAR,
    middle_name VARCHAR,
    subject_id VARCHAR,
    subject_name VARCHAR,
    semester_points INTEGER,
    test_points INTEGER,
    rating_indicator INTEGER,
    final_grade VARCHAR,
    academic_year VARCHAR,
    course INTEGER,
    semester INTEGER,
    conduct_date DATE,
    teacher_name VARCHAR
) AS $$
BEGIN
    RETURN QUERY
    SELECT 
        s.student_id,
        s.last_name,
        s.first_name,
        s.middle_name,
        gs.subject_id,
        sub.subject_name,
        gss.semester_points,
        gss.test_points,
        gss.rating_indicator,
        gss.final_grade,
        gs.academic_year,
        gs.course,
        gs.semester,
        gs.conduct_date,
        CONCAT(
            t.last_name, ' ', LEFT(t.first_name, 1), '.', CASE WHEN t.middle_name IS NOT NULL 
			THEN LEFT(t.middle_name, 1) || '.' 
                 ELSE '' 
            END
        )::VARCHAR AS teacher_name
    FROM students s
    JOIN grade_sheet_students gss ON gss.student_id = s.student_id
    JOIN grade_sheets gs ON gs.sheet_id = gss.sheet_id
    JOIN subjects sub ON sub.subject_id = gs.subject_id
    JOIN teachers t ON t.teacher_id = gs.teacher_id
    WHERE (p_student_id IS NULL OR s.student_id = p_student_id)
      AND (p_start_date IS NULL OR gs.conduct_date >= p_start_date)
      AND (p_end_date IS NULL OR gs.conduct_date <= p_end_date)
      AND (p_academic_year IS NULL OR gs.academic_year = p_academic_year)
      AND (p_semester IS NULL OR gs.semester = p_semester)
    ORDER BY gs.academic_year, gs.semester, sub.subject_name;
END;
$$ LANGUAGE plpgsql;

--3 лабораторная
CREATE SEQUENCE IF NOT EXISTS organizations_id_seq;
CREATE SEQUENCE IF NOT EXISTS warehouses_id_seq;
CREATE SEQUENCE IF NOT EXISTS units_id_seq;
CREATE SEQUENCE IF NOT EXISTS products_id_seq;
CREATE SEQUENCE IF NOT EXISTS documents_id_seq;
CREATE SEQUENCE IF NOT EXISTS document_lines_id_seq;
CREATE SEQUENCE IF NOT EXISTS stock_movements_id_seq;
CREATE SEQUENCE IF NOT EXISTS stock_register_id_seq;

CREATE TABLE organizations (
    id TEXT PRIMARY KEY DEFAULT gen_primary_key_simple('organizations'),
    name VARCHAR(255) NOT NULL,
    inn VARCHAR(12),
    address TEXT,
    phone VARCHAR(50),
    bank_account VARCHAR(50),
    bank_name VARCHAR(255),
    bik VARCHAR(9),
    corr_account VARCHAR(50),
    is_internal BOOLEAN DEFAULT false,
    is_active BOOLEAN DEFAULT true,
    created_at TIMESTAMP DEFAULT NOW()
);

CREATE TABLE warehouses (
    id TEXT PRIMARY KEY DEFAULT gen_primary_key_simple('warehouses'),
    name VARCHAR(255) NOT NULL,
    organization_id TEXT REFERENCES organizations(id) ON DELETE SET NULL,
    address TEXT,
    phone VARCHAR(50),
    is_active BOOLEAN DEFAULT true
);

CREATE TABLE units (
    id TEXT PRIMARY KEY DEFAULT gen_primary_key_simple('units'),
    code VARCHAR(10) UNIQUE NOT NULL,
    name VARCHAR(50) NOT NULL
);

CREATE TABLE products (
    id TEXT PRIMARY KEY DEFAULT gen_primary_key_simple('products'),
    article VARCHAR(100),
    name VARCHAR(255) NOT NULL,
    unit_id TEXT NOT NULL REFERENCES units(id),
    is_food BOOLEAN DEFAULT true,
    weight_per_unit_kg DECIMAL(8,3),
    description TEXT,
    is_active BOOLEAN DEFAULT true
);

CREATE TABLE documents (
    id TEXT PRIMARY KEY DEFAULT gen_primary_key_simple('documents'),
    kind doc_kind NOT NULL,
    reg_year SMALLINT NOT NULL,
    reg_number INTEGER NOT NULL,
    full_number VARCHAR(100),
    doc_date DATE NOT NULL DEFAULT CURRENT_DATE,
    org_id_from TEXT REFERENCES organizations(id),
    org_id_to TEXT REFERENCES organizations(id),
    wh_id_from TEXT REFERENCES warehouses(id),
    wh_id_to TEXT REFERENCES warehouses(id),
    basis TEXT,
    released_by VARCHAR(255),
    received_by VARCHAR(255),
    no_claims BOOLEAN DEFAULT false,
    total_amount DECIMAL(15,2) NOT NULL DEFAULT 0,
    total_qty DECIMAL(12,3) NOT NULL DEFAULT 0,
    status status NOT NULL DEFAULT 'draft',
    posted_at TIMESTAMP,
    created_by VARCHAR(100),
    created_at TIMESTAMP DEFAULT NOW()
);

CREATE TABLE document_lines (
    id TEXT PRIMARY KEY DEFAULT gen_primary_key_simple('document_lines'),
    doc_id TEXT NOT NULL REFERENCES documents(id) ON DELETE CASCADE,
    line_no INT NOT NULL,
    product_id TEXT NOT NULL REFERENCES products(id),
    qty DECIMAL(12,3) NOT NULL CHECK (qty > 0),
    qty_per_package DECIMAL(10,3),
    packages_count INT,
    gross_weight_kg DECIMAL(10,3),
    net_weight_kg DECIMAL(10,3),
    price DECIMAL(15,2) NOT NULL CHECK (price >= 0),
    amount DECIMAL(15,2) GENERATED ALWAYS AS (ROUND(qty * price, 2)) STORED,
    is_service BOOLEAN DEFAULT false,
    notes TEXT,
    UNIQUE (doc_id, line_no)
);

CREATE TABLE stock_movements (
    id TEXT PRIMARY KEY DEFAULT gen_primary_key_simple('stock_movements'),
    doc_id TEXT NOT NULL REFERENCES documents(id),
    doc_kind doc_kind NOT NULL,
    doc_date DATE NOT NULL,
    warehouse_id TEXT NOT NULL REFERENCES warehouses(id),
    product_id TEXT NOT NULL REFERENCES products(id),
    qty_delta DECIMAL(12,3) NOT NULL,
    amount_delta DECIMAL(15,2) NOT NULL,
    created_at TIMESTAMP DEFAULT NOW()
);

CREATE TABLE stock_register (
    id TEXT PRIMARY KEY DEFAULT gen_primary_key_simple('stock_register'),
    doc_id TEXT NOT NULL REFERENCES documents(id) ON DELETE CASCADE,
    doc_line_id TEXT NOT NULL REFERENCES document_lines(id) ON DELETE CASCADE,
    warehouse_id TEXT NOT NULL REFERENCES warehouses(id),
    product_id TEXT NOT NULL REFERENCES products(id),
    receipt_qty DECIMAL(12,3) NOT NULL DEFAULT 0,
    expense_qty DECIMAL(12,3) NOT NULL DEFAULT 0,
    valid_from DATE NOT NULL,
    valid_to DATE,
    posted_at TIMESTAMP DEFAULT NOW(),
    CONSTRAINT chk_qty_non_negative CHECK (receipt_qty >= 0 AND expense_qty >= 0),
    CONSTRAINT chk_not_both_zero CHECK (receipt_qty > 0 OR expense_qty > 0)
);

CREATE INDEX idx_wh_org ON warehouses(organization_id);
CREATE INDEX idx_prod_unit ON products(unit_id);
CREATE INDEX idx_doc_org_from ON documents(org_id_from);
CREATE INDEX idx_doc_org_to ON documents(org_id_to);
CREATE INDEX idx_doc_wh_from ON documents(wh_id_from);
CREATE INDEX idx_doc_wh_to ON documents(wh_id_to);
CREATE INDEX idx_line_doc ON document_lines(doc_id);
CREATE INDEX idx_line_prod ON document_lines(product_id);
CREATE INDEX idx_stockreg_wareh_prod ON stock_register(warehouse_id, product_id);
CREATE INDEX idx_stockreg_valid ON stock_register(valid_from, valid_to);

CREATE OR REPLACE FUNCTION trg_generate_doc_number()
RETURNS TRIGGER AS $$
DECLARE next_num INTEGER;
BEGIN
    SELECT COALESCE(MAX(reg_number), 0) + 1 INTO next_num
    FROM documents
    WHERE reg_year = EXTRACT(YEAR FROM NEW.doc_date) AND kind = NEW.kind;
    NEW.reg_year := EXTRACT(YEAR FROM NEW.doc_date);
    NEW.reg_number := next_num;
    NEW.full_number := 
        CASE NEW.kind
            WHEN 'receipt'   THEN 'ПР-'
            WHEN 'expense'   THEN 'РАСХ-'
            WHEN 'transfer'  THEN 'ПЕР-'
            WHEN 'return_in' THEN 'ВХОД-'
            WHEN 'return_out' THEN 'ИСХ-'
            ELSE UPPER(NEW.kind::TEXT) || '-' 
        END || NEW.reg_year || '-' || LPAD(next_num::TEXT, 6, '0');
    RETURN NEW;
END;
$$ LANGUAGE plpgsql;

CREATE TRIGGER tr_doc_number_gen
BEFORE INSERT ON documents
FOR EACH ROW
WHEN (NEW.reg_number IS NULL OR NEW.full_number IS NULL)
EXECUTE FUNCTION trg_generate_doc_number();

ALTER TABLE documents ADD CONSTRAINT uq_doc_number UNIQUE (kind, reg_year, reg_number);

CREATE OR REPLACE FUNCTION trg_check_inn()
RETURNS TRIGGER AS $$
BEGIN
    IF NEW.inn IS NOT NULL AND NOT validate_inn(NEW.inn) THEN
        RAISE EXCEPTION 'ИНН "%" некорректен', NEW.inn;
    END IF;
    RETURN NEW;
END;
$$ LANGUAGE plpgsql;

CREATE TRIGGER tr_org_inn_check
BEFORE INSERT OR UPDATE OF inn ON organizations
FOR EACH ROW EXECUTE FUNCTION trg_check_inn();

CREATE OR REPLACE FUNCTION report_receipts_by_period(
    p_from DATE, p_to DATE
)
RETURNS TABLE (
    supplier_name TEXT,
    warehouse_name TEXT,
    product_article TEXT,
    product_name TEXT,
    unit_code TEXT,
    total_qty DECIMAL(12,3),
    total_amount DECIMAL(15,2)
) AS $$
BEGIN
    RETURN QUERY
    SELECT
        org.name::TEXT AS supplier_name,
        wh.name::TEXT AS warehouse_name,
        p.article::TEXT AS product_article,
        p.name::TEXT AS product_name,
        u.code::TEXT AS unit_code,
        SUM(dl.qty) AS total_qty,
        SUM(dl.amount) AS total_amount
    FROM documents d
    JOIN organizations org ON d.org_id_from = org.id
    JOIN warehouses wh ON d.wh_id_to = wh.id
    JOIN document_lines dl ON dl.doc_id = d.id
    JOIN products p ON dl.product_id = p.id
    JOIN units u ON p.unit_id = u.id
    WHERE d.kind = 'receipt'
      AND d.doc_date BETWEEN p_from AND p_to
      AND d.status = 'posted'
      AND p.is_food = true
    GROUP BY org.name, wh.name, p.article, p.name, u.code
    ORDER BY org.name, p.article;
END;
$$ LANGUAGE plpgsql;

CREATE OR REPLACE FUNCTION report_expenses_by_period(
    p_from DATE, p_to DATE
)
RETURNS TABLE (
    customer_name TEXT,
    warehouse_name TEXT,
    product_article TEXT,
    product_name TEXT,
    unit_code TEXT,
    total_qty DECIMAL(12,3),
    total_amount DECIMAL(15,2)
) AS $$
BEGIN
    RETURN QUERY
    SELECT
        org.name::TEXT AS customer_name,
        wh.name::TEXT AS warehouse_name,
        p.article::TEXT AS product_article,
        p.name::TEXT AS product_name,
        u.code::TEXT AS unit_code,
        SUM(dl.qty) AS total_qty,
        SUM(dl.amount) AS total_amount
    FROM documents d
    JOIN organizations org ON d.org_id_to = org.id
    JOIN warehouses wh ON d.wh_id_from = wh.id
    JOIN document_lines dl ON dl.doc_id = d.id
    JOIN products p ON dl.product_id = p.id
    JOIN units u ON p.unit_id = u.id
    WHERE d.kind = 'expense'
      AND d.doc_date BETWEEN p_from AND p_to
      AND d.status = 'posted'
      AND p.is_food = true
    GROUP BY org.name, wh.name, p.article, p.name, u.code
    ORDER BY org.name, p.article;
END;
$$ LANGUAGE plpgsql;

CREATE OR REPLACE FUNCTION report_profit_by_product()
RETURNS TABLE (
    product_article TEXT,
    product_name TEXT,
    unit_code TEXT,
    qty_purchased DECIMAL(12,3),
    avg_purchase_price DECIMAL(15,2),
    qty_sold DECIMAL(12,3),
    avg_sale_price DECIMAL(15,2),
    revenue DECIMAL(15,2),
    cost DECIMAL(15,2),
    profit DECIMAL(15,2)
) AS $$
BEGIN
    RETURN QUERY
    WITH purchases AS (
        SELECT
            dl.product_id,
            SUM(dl.qty) AS qty_purchased,
            SUM(dl.amount) / NULLIF(SUM(dl.qty), 0) AS avg_purchase_price
        FROM documents d
        JOIN document_lines dl ON d.id = dl.doc_id
        WHERE d.kind = 'receipt' AND d.status = 'posted'
        GROUP BY dl.product_id
    ),
    sales AS (
        SELECT
            dl.product_id,
            SUM(dl.qty) AS qty_sold,
            SUM(dl.amount) / NULLIF(SUM(dl.qty), 0) AS avg_sale_price,
            SUM(dl.amount) AS revenue
        FROM documents d
        JOIN document_lines dl ON d.id = dl.doc_id
        WHERE d.kind = 'expense' AND d.status = 'posted'
        GROUP BY dl.product_id
    )
    SELECT
        p.article::TEXT AS product_article,
        p.name::TEXT AS product_name,
        u.code::TEXT AS unit_code,
        COALESCE(pr.qty_purchased, 0) AS qty_purchased,
        COALESCE(pr.avg_purchase_price, 0) AS avg_purchase_price,
        COALESCE(sl.qty_sold, 0) AS qty_sold,
        COALESCE(sl.avg_sale_price, 0) AS avg_sale_price,
        COALESCE(sl.revenue, 0) AS revenue,
        COALESCE(pr.avg_purchase_price * sl.qty_sold, 0) AS cost,
        COALESCE(sl.revenue - (pr.avg_purchase_price * sl.qty_sold), 0) AS profit
    FROM products p
    JOIN units u ON p.unit_id = u.id
    LEFT JOIN purchases pr ON pr.product_id = p.id
    LEFT JOIN sales sl ON sl.product_id = p.id
    WHERE p.is_food = true
      AND (COALESCE(sl.qty_sold, 0) > 0 OR COALESCE(pr.qty_purchased, 0) > 0)
    ORDER BY p.article;
END;
$$ LANGUAGE plpgsql;

CREATE OR REPLACE FUNCTION report_stock_on_date(p_date DATE)
RETURNS TABLE (
    warehouse_name TEXT,
    product_article TEXT,
    product_name TEXT,
    unit_code TEXT,
    stock_qty DECIMAL(12,3),
    stock_amount DECIMAL(15,2)
) AS $$
BEGIN
    RETURN QUERY
    SELECT
        w.name::TEXT AS warehouse_name,
        p.article::TEXT AS product_article,
        p.name::TEXT AS product_name,
        u.code::TEXT AS unit_code,
        COALESCE(SUM(sr.receipt_qty - sr.expense_qty), 0) AS stock_qty,
        COALESCE(SUM(
            (sr.receipt_qty - sr.expense_qty) *
            (SELECT dl2.price
             FROM document_lines dl2
             WHERE dl2.id = sr.doc_line_id
             LIMIT 1)
        ), 0)::DECIMAL(15,2) AS stock_amount
    FROM stock_register sr
    JOIN warehouses w ON sr.warehouse_id = w.id
    JOIN products p ON sr.product_id = p.id
    JOIN units u ON p.unit_id = u.id
    WHERE sr.valid_from <= p_date
      AND (sr.valid_to IS NULL OR sr.valid_to >= p_date)
      AND p.is_food = true
    GROUP BY w.name, p.article, p.name, u.code
    HAVING SUM(sr.receipt_qty - sr.expense_qty) > 0
    ORDER BY w.name, p.article;
END;
$$ LANGUAGE plpgsql;

CREATE OR REPLACE FUNCTION report_customers_stats()
RETURNS TABLE (
    customer_name TEXT,
    total_orders BIGINT,
    total_qty DECIMAL(12,3),
    total_weight_kg DECIMAL(10,3),
    total_amount DECIMAL(15,2)
) AS $$
BEGIN
    RETURN QUERY
    SELECT
        org.name::TEXT,
        COUNT(DISTINCT d.id),
        SUM(dl.qty),
        SUM(
            CASE WHEN p.weight_per_unit_kg IS NOT NULL
                 THEN dl.qty * p.weight_per_unit_kg
                 ELSE 0
            END
        ),
        SUM(dl.amount)
    FROM documents d
    JOIN organizations org ON d.org_id_to = org.id
    JOIN document_lines dl ON dl.doc_id = d.id
    JOIN products p ON dl.product_id = p.id
    WHERE d.kind = 'expense'
      AND d.status = 'posted'
      AND p.is_food = true
    GROUP BY org.name
    ORDER BY 5 DESC;
END;
$$ LANGUAGE plpgsql;

-- данные 2 лабораторная 
DO $$
BEGIN
    INSERT INTO universities (university_id, university_name) 
    VALUES 
        (gen_primary_key_simple('universities'), 'Московский Государственный Университет'),
        (gen_primary_key_simple('universities'), 'Санкт-Петербургский Государственный Университет');

    INSERT INTO institutes_faculties (institute_id, institute_name, university_id)
    VALUES 
        (gen_primary_key_simple('institutes_faculties'), 'Факультет вычислительной математики и кибернетики', 
         (SELECT university_id FROM universities WHERE university_name = 'Московский Государственный Университет')),
        (gen_primary_key_simple('institutes_faculties'), 'Факультет прикладной математики и процессов управления', 
         (SELECT university_id FROM universities WHERE university_name = 'Санкт-Петербургский Государственный Университет'));

    INSERT INTO departments (department_id, department_name, institute_id)
    VALUES 
        (gen_primary_key_simple('departments'), 'Кафедра информатики', 
         (SELECT institute_id FROM institutes_faculties WHERE institute_name = 'Факультет вычислительной математики и кибернетики')),
        (gen_primary_key_simple('departments'), 'Кафедра теоретической физики', 
         (SELECT institute_id FROM institutes_faculties WHERE institute_name = 'Факультет прикладной математики и процессов управления'));

    INSERT INTO cities (city_id, city_name) 
    VALUES 
        (gen_primary_key_simple('cities'), 'Москва'),
        (gen_primary_key_simple('cities'), 'Санкт-Петербург');

    INSERT INTO schools (school_id, school_name, city_id) 
    VALUES 
        (gen_primary_key_simple('schools'), 'Школа №548', (SELECT city_id FROM cities WHERE city_name = 'Москва')),
        (gen_primary_key_simple('schools'), 'Школа №239', (SELECT city_id FROM cities WHERE city_name = 'Санкт-Петербург'));

    INSERT INTO study_groups (group_id, group_name, institute_id, course, study_form)
    VALUES 
        (gen_primary_key_simple('study_groups'), 'ВМК-101', 
         (SELECT institute_id FROM institutes_faculties WHERE institute_name = 'Факультет вычислительной математики и кибернетики'), 1, 'Очная'),
        (gen_primary_key_simple('study_groups'), 'АППУ-202', 
         (SELECT institute_id FROM institutes_faculties WHERE institute_name = 'Факультет прикладной математики и процессов управления'), 2, 'Заочная');

    INSERT INTO subjects (subject_id, subject_name, department_id, control_form)
    VALUES 
        (gen_primary_key_simple('subjects'), 'Программирование', 
         (SELECT department_id FROM departments WHERE department_name = 'Кафедра информатики'), 'Экзамен'),
        (gen_primary_key_simple('subjects'), 'Физика', 
         (SELECT department_id FROM departments WHERE department_name = 'Кафедра теоретической физики'), 'Зачет');

    INSERT INTO teachers (teacher_id, last_name, first_name, middle_name, department_id, academic_degree)
    VALUES 
        (gen_primary_key_simple('teachers'), 'Иванов', 'Алексей', 'Петрович', 
         (SELECT department_id FROM departments WHERE department_name = 'Кафедра информатики'), 'Кандидат наук'),
        (gen_primary_key_simple('teachers'), 'Петрова', 'Мария', 'Сергеевна', 
         (SELECT department_id FROM departments WHERE department_name = 'Кафедра теоретической физики'), 'Доктор наук');

    INSERT INTO students (student_id, last_name, first_name, middle_name, group_id, city_id, school_id, enrollment_year, inn, snils)
    VALUES 
        (gen_primary_key_simple('students'), 'Сидоров', 'Андрей', 'Алексеевич', 
         (SELECT group_id FROM study_groups WHERE group_name = 'ВМК-101'),
         (SELECT city_id FROM cities WHERE city_name = 'Москва'),
         (SELECT school_id FROM schools WHERE school_name = 'Школа №548'), 2023, '868387531496', '92721579727'),
        (gen_primary_key_simple('students'), 'Кузнецова', 'Елена', 'Дмитриевна', 
         (SELECT group_id FROM study_groups WHERE group_name = 'АППУ-202'),
         (SELECT city_id FROM cities WHERE city_name = 'Санкт-Петербург'),
         (SELECT school_id FROM schools WHERE school_name = 'Школа №239'), 2022, '904399723601', '67950397256');

    INSERT INTO grade_sheets (sheet_id, sheet_number, university_id, institute_id, department_id, group_id, subject_id, teacher_id, academic_year, course, semester, study_form, control_form, conduct_date, status, creation_date)
    VALUES 
        (gen_primary_key_simple('grade_sheets'), 'ВМК-001', 
         (SELECT university_id FROM universities WHERE university_name = 'Московский Государственный Университет'),
         (SELECT institute_id FROM institutes_faculties WHERE institute_name = 'Факультет вычислительной математики и кибернетики'),
         (SELECT department_id FROM departments WHERE department_name = 'Кафедра информатики'),
         (SELECT group_id FROM study_groups WHERE group_name = 'ВМК-101'),
         (SELECT subject_id FROM subjects WHERE subject_name = 'Программирование'),
         (SELECT teacher_id FROM teachers WHERE last_name = 'Иванов'), '2023/2024', 1, 1, 'Очная', 'Экзамен', '2024-01-15', 'Закрыта', '2023-09-01'),
        (gen_primary_key_simple('grade_sheets'), 'АППУ-002', 
         (SELECT university_id FROM universities WHERE university_name = 'Санкт-Петербургский Государственный Университет'),
         (SELECT institute_id FROM institutes_faculties WHERE institute_name = 'Факультет прикладной математики и процессов управления'),
         (SELECT department_id FROM departments WHERE department_name = 'Кафедра теоретической физики'),
         (SELECT group_id FROM study_groups WHERE group_name = 'АППУ-202'),
         (SELECT subject_id FROM subjects WHERE subject_name = 'Физика'),
         (SELECT teacher_id FROM teachers WHERE last_name = 'Петрова'), '2023/2024', 2, 2, 'Заочная', 'Зачет', '2024-06-10', 'Открыта', '2024-02-01');

    INSERT INTO grade_sheet_students (record_id, sheet_id, student_id, semester_points, test_points, rating_indicator, final_grade, teacher_signature)
    VALUES 
        (gen_primary_key_simple('grade_sheet_students'), 
         (SELECT sheet_id FROM grade_sheets WHERE sheet_number = 'ВМК-001'),
         (SELECT student_id FROM students WHERE last_name = 'Сидоров'), 85, 90, 88, 'Отлично', true),
        (gen_primary_key_simple('grade_sheet_students'), 
         (SELECT sheet_id FROM grade_sheets WHERE sheet_number = 'АППУ-002'),
         (SELECT student_id FROM students WHERE last_name = 'Кузнецова'), 70, 75, 72, 'Хорошо', true),
        (gen_primary_key_simple('grade_sheet_students'), 
         (SELECT sheet_id FROM grade_sheets WHERE sheet_number = 'ВМК-001'),
         (SELECT student_id FROM students WHERE last_name = 'Кузнецова'), 60, 65, 62, 'Удовлетворительно', true);
END $$;
-- 3 лабораторная данные
INSERT INTO units (code, name) VALUES 
    ('шт', 'штука'), 
    ('кг', 'килограмм'), 
    ('л', 'литр');

INSERT INTO organizations (name, inn, is_internal) VALUES 
    ('Поставщик "Фермер Иванов"', '272057741381', false),
    ('Покупатель "ВкусВилл"', '7734443270', false),
    ('Наша организация', '7736050003', true);

DO $$
DECLARE
    v_org_internal TEXT;
    v_org_supplier TEXT;
    v_org_customer TEXT;
    v_wh_id TEXT;
    v_unit_l TEXT;
    v_unit_kg TEXT;
    v_prod_milk TEXT;
    v_prod_cheese TEXT;
    v_doc1 TEXT;
    v_doc2 TEXT;
    v_doc3 TEXT;
    v_doc4 TEXT;
BEGIN
    SELECT id INTO v_org_supplier FROM organizations WHERE name = 'Поставщик "Фермер Иванов"';
    SELECT id INTO v_org_customer FROM organizations WHERE name = 'Покупатель "ВкусВилл"';
    SELECT id INTO v_org_internal FROM organizations WHERE name = 'Наша организация';

    INSERT INTO warehouses (name, organization_id) 
    VALUES ('Основной склад', v_org_internal) 
    RETURNING id INTO v_wh_id;

    SELECT id INTO v_unit_l FROM units WHERE code = 'л';
    SELECT id INTO v_unit_kg FROM units WHERE code = 'кг';

    INSERT INTO products (article, name, unit_id, is_food, weight_per_unit_kg)
    VALUES ('M001', 'Молоко 1л', v_unit_l, true, 1.03) 
    RETURNING id INTO v_prod_milk;

    INSERT INTO products (article, name, unit_id, is_food, weight_per_unit_kg)
    VALUES ('S001', 'Сыр "Российский"', v_unit_kg, true, 0.5) 
    RETURNING id INTO v_prod_cheese;

    INSERT INTO documents (kind, doc_date, org_id_from, wh_id_to, total_amount, total_qty, status)
    VALUES ('receipt', '2025-03-15', v_org_supplier, v_wh_id, 50000.00, 1000, 'posted')
    RETURNING id INTO v_doc1;

    INSERT INTO documents (kind, doc_date, org_id_from, wh_id_to, total_amount, total_qty, status)
    VALUES ('receipt', '2025-03-15', v_org_supplier, v_wh_id, 60000.00, 200, 'posted')
    RETURNING id INTO v_doc2;

    INSERT INTO documents (kind, doc_date, org_id_to, wh_id_from, total_amount, total_qty, status)
    VALUES ('expense', '2025-03-16', v_org_customer, v_wh_id, 14000.00, 200, 'posted')
    RETURNING id INTO v_doc3;

    INSERT INTO documents (kind, doc_date, org_id_to, wh_id_from, total_amount, total_qty, status)
    VALUES ('expense', '2025-03-16', v_org_customer, v_wh_id, 22500.00, 50, 'posted')
    RETURNING id INTO v_doc4;

    INSERT INTO document_lines (doc_id, line_no, product_id, qty, price, is_service)
    VALUES (v_doc1, 1, v_prod_milk, 1000, 50.00, false);

    INSERT INTO document_lines (doc_id, line_no, product_id, qty, price, is_service)
    VALUES (v_doc2, 1, v_prod_cheese, 200, 300.00, false);

    INSERT INTO document_lines (doc_id, line_no, product_id, qty, price, is_service)
    VALUES (v_doc3, 1, v_prod_milk, 200, 70.00, false);

    INSERT INTO document_lines (doc_id, line_no, product_id, qty, price, is_service)
    VALUES (v_doc4, 1, v_prod_cheese, 50, 450.00, false);

    INSERT INTO stock_register (doc_id, doc_line_id, warehouse_id, product_id, receipt_qty, expense_qty, valid_from)
    SELECT v_doc1, dl.id, v_wh_id, v_prod_milk, 1000, 0, '2025-03-15'
    FROM document_lines dl WHERE dl.doc_id = v_doc1;

    INSERT INTO stock_register (doc_id, doc_line_id, warehouse_id, product_id, receipt_qty, expense_qty, valid_from)
    SELECT v_doc2, dl.id, v_wh_id, v_prod_cheese, 200, 0, '2025-03-15'
    FROM document_lines dl WHERE dl.doc_id = v_doc2;

    INSERT INTO stock_register (doc_id, doc_line_id, warehouse_id, product_id, receipt_qty, expense_qty, valid_from)
    SELECT v_doc3, dl.id, v_wh_id, v_prod_milk, 0, 200, '2025-03-16'
    FROM document_lines dl WHERE dl.doc_id = v_doc3;

    INSERT INTO stock_register (doc_id, doc_line_id, warehouse_id, product_id, receipt_qty, expense_qty, valid_from)
    SELECT v_doc4, dl.id, v_wh_id, v_prod_cheese, 0, 50, '2025-03-16'
    FROM document_lines dl WHERE dl.doc_id = v_doc4;
END $$;
--2 лабораторная
SELECT gen_primary_key_simple('students') AS next_student_id;
SELECT inn FROM students;
SELECT * FROM report_student_performance;
SELECT * FROM report_subject_performance;
SELECT * FROM report_teacher_performance;
SELECT * FROM report_department_performance;
SELECT * FROM report_city_performance;
SELECT * FROM report_school_performance;
SELECT * FROM get_student_grade_report(
    p_student_id => (SELECT student_id FROM students WHERE last_name = 'Сидоров')
);
SELECT * FROM get_student_grade_report(
    p_student_id => (SELECT student_id FROM students WHERE last_name = 'Кузнецова')
);
--3 лабораторная
SELECT id, name FROM organizations;
SELECT inn, name FROM organizations;
SELECT doc_kind FROM stock_movements;
SELECT id, full_number FROM documents;
SELECT * FROM report_stock_on_date('2025-03-17'::DATE);
SELECT * FROM report_receipts_by_period('2025-03-01'::DATE, '2025-03-31'::DATE);
SELECT * FROM report_expenses_by_period('2025-03-01'::DATE, '2025-03-31'::DATE);
SELECT * FROM report_profit_by_product();
SELECT * FROM report_customers_stats();