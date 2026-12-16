-- ============================================================
-- PYTHON-STYLE BYTECODE VIRTUAL MACHINE
-- PostgreSQL 15+
--
-- Implements a custom educational bytecode instruction set.
-- It does not execute actual CPython .pyc files.
-- ============================================================

DROP TABLE IF EXISTS bytecode_execution_results;
DROP TABLE IF EXISTS bytecode_instructions;

CREATE TABLE bytecode_instructions (
    instruction_id INTEGER PRIMARY KEY,
    opcode TEXT NOT NULL CHECK (
        opcode IN (
            'LOAD_CONST',
            'BINARY_ADD',
            'BINARY_MULTIPLY',
            'PRINT',
            'HALT'
        )
    ),
    operand BIGINT,

    CHECK (
        (opcode = 'LOAD_CONST' AND operand IS NOT NULL)
        OR
        (opcode <> 'LOAD_CONST' AND operand IS NULL)
    )
);

CREATE TABLE bytecode_execution_results (
    result_id BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    instruction_id INTEGER NOT NULL
        REFERENCES bytecode_instructions(instruction_id),
    output_value BIGINT NOT NULL,
    executed_at TIMESTAMPTZ NOT NULL DEFAULT CURRENT_TIMESTAMP
);

-- Program: PRINT((7 + 5) * 3)

INSERT INTO bytecode_instructions
    (instruction_id, opcode, operand)
VALUES
    (0, 'LOAD_CONST', 7),
    (1, 'LOAD_CONST', 5),
    (2, 'BINARY_ADD', NULL),
    (3, 'LOAD_CONST', 3),
    (4, 'BINARY_MULTIPLY', NULL),
    (5, 'PRINT', NULL),
    (6, 'HALT', NULL);

-- ============================================================
-- BYTECODE VALIDATION AND EXECUTION
-- ============================================================

DO $$
DECLARE
    instruction RECORD;
    program_length INTEGER;
    halt_count INTEGER := 0;
    stack_depth INTEGER := 0;
    maximum_stack_depth INTEGER := 0;
    instruction_number INTEGER := 0;

    operand_stack BIGINT[] := ARRAY[]::BIGINT[];
    left_value BIGINT;
    right_value BIGINT;
    computed_value BIGINT;

    result_count INTEGER := 0;
    final_result BIGINT;
    max_bigint NUMERIC := 9223372036854775807;
    min_bigint NUMERIC := -9223372036854775808;
BEGIN
    SELECT COUNT(*)
    INTO program_length
    FROM bytecode_instructions;

    IF program_length = 0 THEN
        RAISE EXCEPTION 'Bytecode cannot be empty.';
    END IF;

    -- Require contiguous instruction addresses.
    IF (
        SELECT COUNT(*)
        FROM bytecode_instructions
    ) <> (
        SELECT COUNT(DISTINCT instruction_id)
        FROM bytecode_instructions
    ) THEN
        RAISE EXCEPTION 'Duplicate instruction addresses.';
    END IF;

    IF (
        SELECT MIN(instruction_id)
        FROM bytecode_instructions
    ) <> 0
    OR (
        SELECT MAX(instruction_id)
        FROM bytecode_instructions
    ) <> program_length - 1 THEN
        RAISE EXCEPTION 'Instruction addresses must be contiguous.';
    END IF;

    -- Require exactly one HALT at the end.
    SELECT COUNT(*)
    INTO halt_count
    FROM bytecode_instructions
    WHERE opcode = 'HALT';

    IF halt_count <> 1 THEN
        RAISE EXCEPTION 'Exactly one HALT is required.';
    END IF;

    IF (
        SELECT opcode
        FROM bytecode_instructions
        ORDER BY instruction_id DESC
        LIMIT 1
    ) <> 'HALT' THEN
        RAISE EXCEPTION 'Program must end with HALT.';
    END IF;

    -- Static stack-depth validation.
    FOR instruction IN
        SELECT *
        FROM bytecode_instructions
        ORDER BY instruction_id
    LOOP
        instruction_number := instruction.instruction_id;

        RAISE NOTICE 'Instruction %: %',
            instruction_number,
            instruction.opcode;

        CASE instruction.opcode
            WHEN 'LOAD_CONST' THEN
                IF instruction.operand IS NULL THEN
                    RAISE EXCEPTION
                        'LOAD_CONST requires an operand.';
                END IF;

                stack_depth := stack_depth + 1;

            WHEN 'BINARY_ADD', 'BINARY_MULTIPLY' THEN
                IF instruction.operand IS NOT NULL THEN
                    RAISE EXCEPTION
                        '% cannot accept an operand.',
                        instruction.opcode;
                END IF;

                IF stack_depth < 2 THEN
                    RAISE EXCEPTION
                        'Stack underflow at instruction %.',
                        instruction_number;
                END IF;

                stack_depth := stack_depth - 1;

            WHEN 'PRINT' THEN
                IF instruction.operand IS NOT NULL THEN
                    RAISE EXCEPTION
                        'PRINT cannot accept an operand.';
                END IF;

                IF stack_depth < 1 THEN
                    RAISE EXCEPTION
                        'Stack underflow at PRINT.';
                END IF;

                stack_depth := stack_depth - 1;

            WHEN 'HALT' THEN
                IF instruction.operand IS NOT NULL THEN
                    RAISE EXCEPTION
                        'HALT cannot accept an operand.';
                END IF;

                IF stack_depth <> 0 THEN
                    RAISE EXCEPTION
                        'Stack must be empty at HALT.';
                END IF;

            ELSE
                RAISE EXCEPTION
                    'Unsupported opcode: %',
                    instruction.opcode;
        END CASE;

        maximum_stack_depth :=
            GREATEST(maximum_stack_depth, stack_depth);
    END LOOP;

    RAISE NOTICE 'Maximum stack depth: %',
        maximum_stack_depth;

    -- Execute validated instructions.
    FOR instruction IN
        SELECT *
        FROM bytecode_instructions
        ORDER BY instruction_id
    LOOP
        CASE instruction.opcode
            WHEN 'LOAD_CONST' THEN
                operand_stack := array_append(
                    operand_stack,
                    instruction.operand
                );

            WHEN 'BINARY_ADD' THEN
                right_value := operand_stack[
                    array_length(operand_stack, 1)
                ];

                operand_stack := operand_stack[
                    1:array_length(operand_stack, 1) - 1
                ];

                left_value := operand_stack[
                    array_length(operand_stack, 1)
                ];

                operand_stack := operand_stack[
                    1:array_length(operand_stack, 1) - 1
                ];

                computed_value :=
                    left_value::NUMERIC + right_value::NUMERIC;

                IF computed_value > max_bigint
                   OR computed_value < min_bigint THEN
                    RAISE EXCEPTION 'Integer addition overflow.';
                END IF;

                operand_stack := array_append(
                    operand_stack,
                    computed_value::BIGINT
                );

            WHEN 'BINARY_MULTIPLY' THEN
                right_value := operand_stack[
                    array_length(operand_stack, 1)
                ];

                operand_stack := operand_stack[
                    1:array_length(operand_stack, 1) - 1
                ];

                left_value := operand_stack[
                    array_length(operand_stack, 1)
                ];

                operand_stack := operand_stack[
                    1:array_length(operand_stack, 1) - 1
                ];

                computed_value :=
                    left_value::NUMERIC * right_value::NUMERIC;

                IF computed_value > max_bigint
                   OR computed_value < min_bigint THEN
                    RAISE EXCEPTION 'Integer multiplication overflow.';
                END IF;

                operand_stack := array_append(
                    operand_stack,
                    computed_value::BIGINT
                );

            WHEN 'PRINT' THEN
                final_result := operand_stack[
                    array_length(operand_stack, 1)
                ];

                operand_stack := operand_stack[
                    1:array_length(operand_stack, 1) - 1
                ];

                INSERT INTO bytecode_execution_results (
                    instruction_id,
                    output_value
                )
                VALUES (
                    instruction.instruction_id,
                    final_result
                );

                result_count := result_count + 1;

                RAISE NOTICE 'OUTPUT: %', final_result;

            WHEN 'HALT' THEN
                EXIT;

            ELSE
                RAISE EXCEPTION 'Unexpected opcode.';
        END CASE;
    END LOOP;

    IF result_count <> 1 THEN
        RAISE EXCEPTION 'Unexpected number of output values.';
    END IF;

    IF final_result <> 36 THEN
        RAISE EXCEPTION
            'Unexpected execution result: %',
            final_result;
    END IF;

    RAISE NOTICE 'Execution completed successfully.';
END;
$$;

-- ============================================================
-- DISPLAY EXECUTION RESULTS
-- ============================================================

SELECT
    result_id,
    instruction_id,
    output_value,
    executed_at
FROM bytecode_execution_results
ORDER BY result_id;
