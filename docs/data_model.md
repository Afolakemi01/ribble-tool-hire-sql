1. Entities and relationships, with cardinality in words

Entities:
- DEPOT
- CUSTOMER
- CATEGORY
- TOOL
- HIRE
- HIRE_LINE

Relationships:
- DEPOT – TOOL: One depot can have zero or many tools, and each tool belongs to exactly one depot.
- DEPOT – HIRE: One depot can receive zero or many hires, and each hire is made at exactly one depot.
- CUSTOMER – HIRE: One customer can make zero or many hires, and each hire is made by exactly one customer.
- HIRE – HIRE_LINE: One hire must contain one or many hire lines, and each hire line belongs to exactly one hire.
- TOOL – HIRE_LINE: One tool can appear in zero or many hire lines, and each hire line refers to exactly one tool.
- CATEGORY – TOOL: One category can classify zero or many tools, and each tool belongs to exactly one category.

2. Mermaid ER diagram
```mermaid
erDiagram
DEPOT ||--o{ TOOL : stores
DEPOT ||--o{ HIRE : receives
CUSTOMER ||--o{ HIRE : makes
HIRE ||--|{ HIRE_LINE : contains
TOOL ||--o{ HIRE_LINE : included_in
CATEGORY ||--o{ TOOL : classifies

DEPOT {
    string depot_code PK
    string depot_name
    string town
}

CUSTOMER {
    string customer_id PK
    string customer_name
    string email UK
    string account_type
}

CATEGORY {
    int category_id PK
    string category_name UK
}

HIRE {
    string hire_ref PK
    string customer_id FK
    string depot_code FK
    date hire_date
    date due_date
    date returned_date
}

TOOL {
    string tool_code PK
    string tool_name
    int category_id FK
    string depot_code FK
    numeric day_rate
}

HIRE_LINE {
    string hire_ref PK, FK
    string tool_code PK, FK
    numeric day_rate "rate at time of hire"
}
```

3. Keys: natural keys and surrogate keys
Key explanations:
- DEPOT: Natural key. depot_code is a stable, short code that the business already uses.
- CUSTOMER: Natural key. customer_id is already used by the business to identify customers.
- HIRE: Natural key. hire_ref is already used by the business to identify hires.
- TOOL: Natural key. tool_code is a short, stable code already used by the business.
- CATEGORY: Surrogate key. The business does not currently have an identifier for categories, so we generate one.
- HIRE_LINE: Composite natural key made up of hire_ref and tool_code, which together identify each tool within a hire.
- HIRE_LINE.day_rate: The tool's day rate is copied onto each hire line when the hire is made, so a later price change does not alter the value of past hires.

4. Lookup table or CHECK?
Category: Lookup table, because there are several tool categories, and the business rules state that Head Office adds new categories a few times a year. A lookup table is appropriate because new categories can easily be inserted without changing the database structure.

Account type: CHECK constraint, because the business rules state that the account types are fixed and have not changed in the last 20 years. Therefore, a CHECK constraint can restrict the values to the two permitted types.

5. State the grain of your hire-lines table in one sentence
HIRE_LINE contains one tool per hire per row.

6. Name the one business rule your constraints can't enforce, and the parent-side minimum.
Standard primary key and foreign key constraints cannot enforce the rule that every hire must contain at least one tool. Although the ER diagram specifies a minimum of one HIRE_LINE per HIRE, a foreign key cannot enforce this parent-side minimum.

Standard foreign key constraints also cannot easily enforce the rule that every tool included in a hire must belong to the same depot as the hire.
