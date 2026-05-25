-- Question 1: Contest Leaderboard Analysis
WITH max_problem_scores AS (
    SELECT 
        contest_id,
        student_id,
        problem_id,
        MAX(score) AS max_p_score,
        MIN(runtime_ms) AS min_p_runtime
    FROM submissions
    WHERE contest_id IS NOT NULL
    GROUP BY contest_id, student_id, problem_id
),
student_contest_totals AS (
    SELECT 
        m.contest_id,
        m.student_id,
        s.full_name,
        SUM(m.max_p_score) AS total_score,
        SUM(m.min_p_runtime) AS total_runtime
    FROM max_problem_scores m
    JOIN students s ON m.student_id = s.student_id
    GROUP BY m.contest_id, m.student_id
)
SELECT 
    contest_id,
    student_id,
    full_name,
    total_score,
    total_runtime,
    DENSE_RANK() OVER (
        PARTITION BY contest_id 
        ORDER BY total_score DESC, total_runtime ASC
    ) AS leaderboard_rank
FROM student_contest_totals;

-- Question 2: Plagiarism Risk Matrix
SELECT 
    pf.flag_id,
    sub1.student_id AS student_id_1,
    s1.full_name AS student_name_1,
    sub2.student_id AS student_id_2,
    s2.full_name AS student_name_2,
    pf.similarity_score,
    pf.flag_status,
    sub1.problem_id
FROM plagiarism_flags pf
JOIN submissions sub1 ON pf.submission_id = sub1.submission_id
JOIN submissions sub2 ON pf.matched_submission_id = sub2.submission_id
JOIN students s1 ON sub1.student_id = s1.student_id
JOIN students s2 ON sub2.student_id = s2.student_id
WHERE pf.similarity_score >= 70.0 
  AND sub1.student_id < sub2.student_id;

-- Question 3: Low Attendance Risk Analysis
WITH total_course_sessions AS (
    SELECT course_id, COUNT(session_id) AS total_sessions
    FROM sessions GROUP BY course_id
),
student_attended_sessions AS (
    SELECT 
        se.course_id,
        a.student_id,
        COUNT(CASE WHEN a.attendance_status = 'present' THEN 1 END) AS attended_count
    FROM attendance a
    JOIN sessions se ON a.session_id = se.session_id
    GROUP BY se.course_id, a.student_id
)
SELECT 
    s.student_id,
    s.full_name,
    e.course_id,
    c.course_title,
    sas.attended_count,
    tcs.total_sessions,
    ROUND((CAST(sas.attended_count AS REAL) / tcs.total_sessions) * 100, 2) AS attendance_percentage,
    'High Risk' AS risk_status
FROM enrollments e
JOIN students s ON e.student_id = s.student_id
JOIN courses c ON e.course_id = c.course_id
JOIN total_course_sessions tcs ON e.course_id = tcs.course_id
JOIN student_attended_sessions sas ON e.course_id = sas.course_id AND e.student_id = sas.student_id
WHERE e.enrollment_status = 'active'
  AND (CAST(sas.attended_count AS REAL) / tcs.total_sessions) < 0.75;

-- Question 4: Problem Difficulty Audit
WITH problem_metrics AS (
    SELECT 
        problem_id,
        COUNT(submission_id) AS total_subs,
        COUNT(CASE WHEN status != 'Accepted' THEN 1 END) AS failed_subs
    FROM submissions GROUP BY problem_id
)
SELECT 
    p.problem_id,
    p.problem_code,
    p.title,
    p.difficulty AS current_assigned_difficulty,
    ROUND((CAST(pm.failed_subs AS REAL) / pm.total_subs) * 100, 2) AS actual_failure_rate,
    CASE 
        WHEN (CAST(pm.failed_subs AS REAL) / pm.total_subs) > 0.60 THEN 'Hard'
        WHEN (CAST(pm.failed_subs AS REAL) / pm.total_subs) < 0.20 THEN 'Easy'
        ELSE 'Medium'
    END AS recommended_difficulty
FROM problems p JOIN problem_metrics pm ON p.problem_id = pm.problem_id;

-- Question 5: Pending Operational Requests
SELECT 
    operation_id,
    requested_by,
    operation_type,
    target_table,
    target_record_id,
    requested_at,
    reason,
    approval_status
FROM operation_requests
WHERE approval_status = 'pending'
ORDER BY requested_at ASC;
