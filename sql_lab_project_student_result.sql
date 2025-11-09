
-- ===============================
-- SQL LAB PROJECT: Student Result & GPA
-- DB: MySQL 8+ (works on MariaDB with minor tweaks)
-- ===============================

DROP DATABASE IF EXISTS sql_lab_student;
CREATE DATABASE sql_lab_student;
USE sql_lab_student;

-- ========== TABLES ==========
CREATE TABLE student (
  student_id INT PRIMARY KEY AUTO_INCREMENT,
  roll_no VARCHAR(20) NOT NULL UNIQUE,
  name VARCHAR(80) NOT NULL,
  course VARCHAR(40) NOT NULL DEFAULT 'MCA',
  semester TINYINT NOT NULL CHECK (semester BETWEEN 1 AND 8),
  dob DATE NULL
);

CREATE TABLE subject (
  subject_id INT PRIMARY KEY AUTO_INCREMENT,
  code VARCHAR(20) NOT NULL UNIQUE,
  title VARCHAR(80) NOT NULL,
  max_marks INT NOT NULL DEFAULT 100 CHECK (max_marks IN (50, 75, 100)),
  credits TINYINT NOT NULL DEFAULT 4 CHECK (credits BETWEEN 1 AND 6)
);

CREATE TABLE enrollment (
  student_id INT NOT NULL,
  subject_id INT NOT NULL,
  semester TINYINT NOT NULL,
  PRIMARY KEY (student_id, subject_id),
  CONSTRAINT fk_enr_student FOREIGN KEY (student_id) REFERENCES student(student_id) ON DELETE CASCADE,
  CONSTRAINT fk_enr_subject FOREIGN KEY (subject_id) REFERENCES subject(subject_id) ON DELETE RESTRICT,
  CONSTRAINT chk_enr_sem CHECK (semester BETWEEN 1 AND 8)
);

CREATE TABLE marks (
  student_id INT NOT NULL,
  subject_id INT NOT NULL,
  exam ENUM('Mid','End') NOT NULL,
  marks_obtained INT NOT NULL,
  PRIMARY KEY (student_id, subject_id, exam),
  CONSTRAINT fk_marks_student FOREIGN KEY (student_id) REFERENCES student(student_id) ON DELETE CASCADE,
  CONSTRAINT fk_marks_subject FOREIGN KEY (subject_id) REFERENCES subject(subject_id) ON DELETE CASCADE
);

-- ========== SAMPLE DATA ==========
INSERT INTO student (roll_no, name, course, semester, dob) VALUES
  ('25MCI10234','Mansi Rathore','MCA AI&ML',4,'2004-01-15'),
  ('25MCI10237','Chetan Saini','MCA AI&ML',4,'2004-10-02'),
  ('25MCI10211','Aarav Mehta','MCA AI&ML',4,'2004-05-21'),
  ('25MCI10222','Anaya Kapoor','MCA AI&ML',4,'2004-03-09');

INSERT INTO subject (code, title, max_marks, credits) VALUES
  ('25CAP-612','DAA',100,4),
  ('25CAP-601','DBMS',100,4),
  ('25CAP-603','OS',100,3),
  ('25CAP-604','CN',100,3);

INSERT INTO enrollment (student_id, subject_id, semester)
SELECT s.student_id, sub.subject_id, 4
FROM student s CROSS JOIN subject sub;

-- Marks
INSERT INTO marks VALUES
((SELECT student_id FROM student WHERE roll_no='25MCI10234'), (SELECT subject_id FROM subject WHERE code='25CAP-612'), 'Mid', 42),
((SELECT student_id FROM student WHERE roll_no='25MCI10234'), (SELECT subject_id FROM subject WHERE code='25CAP-612'), 'End', 84),
((SELECT student_id FROM student WHERE roll_no='25MCI10234'), (SELECT subject_id FROM subject WHERE code='25CAP-601'), 'Mid', 45),
((SELECT student_id FROM student WHERE roll_no='25MCI10234'), (SELECT subject_id FROM subject WHERE code='25CAP-601'), 'End', 79),
((SELECT student_id FROM student WHERE roll_no='25MCI10237'), (SELECT subject_id FROM subject WHERE code='25CAP-612'), 'Mid', 40),
((SELECT student_id FROM student WHERE roll_no='25MCI10237'), (SELECT subject_id FROM subject WHERE code='25CAP-612'), 'End', 88),
((SELECT student_id FROM student WHERE roll_no='25MCI10237'), (SELECT subject_id FROM subject WHERE code='25CAP-601'), 'Mid', 39),
((SELECT student_id FROM student WHERE roll_no='25MCI10237'), (SELECT subject_id FROM subject WHERE code='25CAP-601'), 'End', 81),
((SELECT student_id FROM student WHERE roll_no='25MCI10211'), (SELECT subject_id FROM subject WHERE code='25CAP-612'), 'Mid', 31),
((SELECT student_id FROM student WHERE roll_no='25MCI10211'), (SELECT subject_id FROM subject WHERE code='25CAP-612'), 'End', 67),
((SELECT student_id FROM student WHERE roll_no='25MCI10222'), (SELECT subject_id FROM subject WHERE code='25CAP-601'), 'Mid', 48),
((SELECT student_id FROM student WHERE roll_no='25MCI10222'), (SELECT subject_id FROM subject WHERE code='25CAP-601'), 'End', 76);

-- ========== FUNCTIONS / TRIGGERS / VIEWS / PROCEDURES ==========
DELIMITER $$
CREATE FUNCTION fn_grade(mark INT, max_mark INT)
RETURNS CHAR(2) DETERMINISTIC
BEGIN
  DECLARE pct DECIMAL(5,2);
  SET pct = (mark / max_mark) * 100;
  RETURN (
    CASE
      WHEN pct >= 90 THEN 'O'
      WHEN pct >= 80 THEN 'A+'
      WHEN pct >= 70 THEN 'A'
      WHEN pct >= 60 THEN 'B+'
      WHEN pct >= 50 THEN 'B'
      WHEN pct >= 40 THEN 'C'
      ELSE 'F'
    END
  );
END $$
DELIMITER ;

DELIMITER $$
CREATE TRIGGER trg_marks_check_before_ins
BEFORE INSERT ON marks
FOR EACH ROW
BEGIN
  DECLARE maxm INT;
  SELECT max_marks INTO maxm FROM subject WHERE subject_id = NEW.subject_id;
  IF NEW.marks_obtained < 0 OR NEW.marks_obtained > maxm THEN
    SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'marks_out_of_range';
  END IF;
END $$
DELIMITER ;

DELIMITER $$
CREATE TRIGGER trg_marks_check_before_upd
BEFORE UPDATE ON marks
FOR EACH ROW
BEGIN
  DECLARE maxm INT;
  SELECT max_marks INTO maxm FROM subject WHERE subject_id = NEW.subject_id;
  IF NEW.marks_obtained < 0 OR NEW.marks_obtained > maxm THEN
    SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'marks_out_of_range';
  END IF;
END $$
DELIMITER ;

CREATE OR REPLACE VIEW vw_transcript AS
SELECT
  s.roll_no,
  s.name AS student_name,
  sub.code AS subject_code,
  sub.title AS subject_title,
  sub.max_marks,
  COALESCE(MAX(CASE WHEN m.exam='Mid' THEN m.marks_obtained END), 0) AS mid_marks,
  COALESCE(MAX(CASE WHEN m.exam='End' THEN m.marks_obtained END), 0) AS end_marks,
  COALESCE(MAX(CASE WHEN m.exam='Mid' THEN m.marks_obtained END), 0)
  + COALESCE(MAX(CASE WHEN m.exam='End' THEN m.marks_obtained END), 0) AS total_marks,
  fn_grade(
    COALESCE(MAX(CASE WHEN m.exam='Mid' THEN m.marks_obtained END), 0)
    + COALESCE(MAX(CASE WHEN m.exam='End' THEN m.marks_obtained END), 0),
    sub.max_marks
  ) AS grade
FROM student s
JOIN enrollment e ON e.student_id = s.student_id
JOIN subject sub ON sub.subject_id = e.subject_id
LEFT JOIN marks m ON m.student_id = s.student_id AND m.subject_id = sub.subject_id
GROUP BY s.roll_no, s.name, sub.code, sub.title, sub.max_marks;

DELIMITER $$
CREATE PROCEDURE sp_add_mark(IN p_roll_no VARCHAR(20), IN p_code VARCHAR(20), IN p_exam ENUM('Mid','End'), IN p_marks INT)
BEGIN
  DECLARE sid INT; DECLARE subid INT;
  SELECT student_id INTO sid FROM student WHERE roll_no = p_roll_no;
  IF sid IS NULL THEN SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT='invalid_student'; END IF;
  SELECT subject_id INTO subid FROM subject WHERE code = p_code;
  IF subid IS NULL THEN SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT='invalid_subject'; END IF;
  INSERT INTO marks(student_id, subject_id, exam, marks_obtained)
  VALUES (sid, subid, p_exam, p_marks)
  ON DUPLICATE KEY UPDATE marks_obtained = VALUES(marks_obtained);
END $$
DELIMITER ;

-- Demo queries (uncomment to run)
-- SELECT * FROM vw_transcript ORDER BY roll_no, subject_code;
-- Subject-wise toppers:
/*
SELECT subject_code, subject_title, roll_no, student_name, total_marks, grade
FROM (
  SELECT vt.*,
         DENSE_RANK() OVER (PARTITION BY subject_code ORDER BY total_marks DESC) AS rnk
  FROM vw_transcript vt
) t
WHERE rnk = 1
ORDER BY subject_code;
*/
-- Rank list per student:
/*
WITH per_sub AS (
  SELECT roll_no, subject_code, total_marks, max_marks FROM vw_transcript
),
per_student AS (
  SELECT roll_no, ROUND(AVG(total_marks/max_marks)*100, 2) AS percent_avg
  FROM per_sub GROUP BY roll_no
)
SELECT roll_no, percent_avg, DENSE_RANK() OVER (ORDER BY percent_avg DESC) AS rank_no
FROM per_student ORDER BY rank_no;
*/
-- Pass/Fail per subject:
/*
SELECT subject_code, subject_title,
       SUM(CASE WHEN (total_marks/max_marks)*100 >= 40 THEN 1 ELSE 0 END) AS pass_count,
       SUM(CASE WHEN (total_marks/max_marks)*100 < 40 THEN 1 ELSE 0 END) AS fail_count
FROM vw_transcript
GROUP BY subject_code, subject_title ORDER BY subject_code;
*/
-- Use procedure:
-- CALL sp_add_mark('25MCI10234','25CAP-604','Mid',44);
-- CALL sp_add_mark('25MCI10234','25CAP-604','End',78);
-- SELECT * FROM vw_transcript WHERE roll_no='25MCI10234' AND subject_code='25CAP-604';
-- Students with no marks yet:
/*
SELECT s.roll_no, s.name FROM student s
LEFT JOIN marks m ON m.student_id = s.student_id
WHERE m.student_id IS NULL;
*/
