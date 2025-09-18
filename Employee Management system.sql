-- ==========================================
-- 1. Database Setup
-- ==========================================
CREATE DATABASE EmployeeDB_Advanced;
GO
USE EmployeeDB_Advanced;
GO

-- ==========================================
-- 2. Tables with Constraints
-- ==========================================

-- Department Table
CREATE TABLE Department (
    DeptID INT PRIMARY KEY IDENTITY(1,1),
    DeptName VARCHAR(50) NOT NULL UNIQUE,
    Budget DECIMAL(12,2) CHECK (Budget > 0)
);

-- Employee Table
CREATE TABLE Employee (
    EmpID INT PRIMARY KEY IDENTITY(1001,1),
    FirstName VARCHAR(50) NOT NULL,
    LastName VARCHAR(50) NOT NULL,
    Email VARCHAR(100) UNIQUE NOT NULL,
    Phone VARCHAR(15),
    HireDate DATE DEFAULT GETDATE(),
    Salary DECIMAL(10,2) CHECK (Salary >= 30000),
    DeptID INT FOREIGN KEY REFERENCES Department(DeptID),
    ManagerID INT NULL
);

-- Self-referencing FK for hierarchy (Employees reporting to Managers)
ALTER TABLE Employee
ADD CONSTRAINT FK_Manager FOREIGN KEY (ManagerID) REFERENCES Employee(EmpID);

-- Project Table
CREATE TABLE Project (
    ProjID INT PRIMARY KEY IDENTITY(5001,1),
    ProjName VARCHAR(100) NOT NULL,
    DeptID INT FOREIGN KEY REFERENCES Department(DeptID),
    StartDate DATE,
    EndDate DATE
);

-- Employee_Project Mapping (Many-to-Many)
CREATE TABLE EmployeeProject (
    EmpID INT FOREIGN KEY REFERENCES Employee(EmpID),
    ProjID INT FOREIGN KEY REFERENCES Project(ProjID),
    Role VARCHAR(50),
    AllocationPct INT CHECK (AllocationPct BETWEEN 0 AND 100),
    PRIMARY KEY (EmpID, ProjID)
);

-- Attendance Table
CREATE TABLE Attendance (
    AttID INT PRIMARY KEY IDENTITY(1,1),
    EmpID INT FOREIGN KEY REFERENCES Employee(EmpID),
    AttDate DATE DEFAULT GETDATE(),
    Status VARCHAR(10) CHECK (Status IN ('Present','Absent','Leave'))
);

-- ==========================================
-- 3. Indexing for Performance
-- ==========================================
-- Index for faster search on Email
CREATE UNIQUE INDEX IX_Employee_Email ON Employee(Email);

-- Index for Attendance reports
CREATE INDEX IX_Attendance_EmpDate ON Attendance(EmpID, AttDate);

-- ==========================================
-- 4. Stored Procedures
-- ==========================================

-- Get Employees by Department with Salary > Threshold
CREATE PROCEDURE GetHighEarnersByDept
    @DeptName VARCHAR(50),
    @MinSalary DECIMAL(10,2)
AS
BEGIN
    SELECT e.EmpID, e.FirstName, e.LastName, e.Salary, d.DeptName
    FROM Employee e
    JOIN Department d ON e.DeptID = d.DeptID
    WHERE d.DeptName = @DeptName AND e.Salary >= @MinSalary
    ORDER BY e.Salary DESC;
END;
GO

-- ==========================================
-- 5. Triggers
-- ==========================================

-- Trigger to prevent overspending department budget
CREATE TRIGGER trg_CheckBudget
ON Employee
AFTER INSERT, UPDATE
AS
BEGIN
    DECLARE @DeptID INT, @TotalSalary DECIMAL(12,2), @Budget DECIMAL(12,2);

    SELECT @DeptID = DeptID FROM inserted;

    SELECT @TotalSalary = SUM(Salary) FROM Employee WHERE DeptID = @DeptID;
    SELECT @Budget = Budget FROM Department WHERE DeptID = @DeptID;

    IF @TotalSalary > @Budget
    BEGIN
        RAISERROR('Department budget exceeded!',16,1);
        ROLLBACK TRANSACTION;
    END
END;
GO

-- ==========================================
-- 6. Views
-- ==========================================

-- View: Employee Project Allocation
CREATE VIEW vw_EmployeeProjectAllocation AS
SELECT e.EmpID, e.FirstName + ' ' + e.LastName AS FullName,
       p.ProjName, ep.Role, ep.AllocationPct
FROM EmployeeProject ep
JOIN Employee e ON ep.EmpID = e.EmpID
JOIN Project p ON ep.ProjID = p.ProjID;

-- ==========================================
-- 7. Functions
-- ==========================================
-- Scalar Function: Calculate Years of Service
CREATE FUNCTION fn_YearsOfService (@HireDate DATE)
RETURNS INT
AS
BEGIN
    RETURN DATEDIFF(YEAR, @HireDate, GETDATE());
END;

-- ==========================================
-- 8. Reports (Queries)
-- ==========================================

-- 1. Average Salary per Department
SELECT d.DeptName, AVG(e.Salary) AS AvgSalary
FROM Employee e
JOIN Department d ON e.DeptID = d.DeptID
GROUP BY d.DeptName;

-- 2. Project-wise Employee Count
SELECT p.ProjName, COUNT(ep.EmpID) AS AssignedEmployees
FROM EmployeeProject ep
JOIN Project p ON ep.ProjID = p.ProjID
GROUP BY p.ProjName;

-- 3. Employees with >5 years service
SELECT EmpID, FirstName, LastName, dbo.fn_YearsOfService(HireDate) AS YearsWorked
FROM Employee
WHERE dbo.fn_YearsOfService(HireDate) > 5;