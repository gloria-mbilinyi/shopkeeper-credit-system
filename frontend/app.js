"use strict";

let token = null;
let role = null;
let currentPage = "dashboard";
let renderVersion = 0;

const $ = id => document.getElementById(id);
const money = value => "TZS " + Number(value ?? 0).toLocaleString("en-TZ");

function element(tag, value = "", className = "") {
    const node = document.createElement(tag);
    node.textContent = value;
    node.className = className;
    return node;
}

function notify(message, error = false) {
    $("notification").textContent = message;
    $("notification").className = error ? "error" : "success";
}

function logout() {
    token = null;
    role = null;
    renderVersion++;
    $("application").hidden = true;
    $("loginPage").hidden = false;
    $("content").replaceChildren();
    $("loginForm").reset();
}

async function api(path, options = {}) {
    const headers = new Headers(options.headers || {});

    if (token) headers.set("Authorization", "Bearer " + token);

    if (options.body && !(options.body instanceof URLSearchParams)) {
        headers.set("Content-Type", "application/json");
        options.body = JSON.stringify(options.body);
    }

    const response = await fetch(path, { ...options, headers });

    if (response.status === 401 && token) {
        logout();
        $("loginError").textContent = "Session expired. Sign in again.";
    }

    if (!response.ok) {
        const data = await response.json().catch(() => ({}));

        const message = typeof data.detail === "string"
            ? data.detail
            : "Request failed. Check your input.";

        throw new Error(message);
    }

    return response.json();
}

$("loginForm").addEventListener("submit", async event => {
    event.preventDefault();

    const form = event.currentTarget;
    const button = form.querySelector("button");
    button.disabled = true;
    $("loginError").textContent = "";

    try {
        const result = await api("/auth/token", {
            method: "POST",
            body: new URLSearchParams(new FormData(form))
        });

        token = result.access_token;
        role = result.role;

        $("userRole").textContent = role; $("auditNav").hidden = role !== "SHOPKEEPER";
        $("loginPage").hidden = true;
        $("application").hidden = false;
        form.reset();

        await navigate("dashboard");

    } catch (error) {
        $("loginError").textContent = error.message;

    } finally {
        button.disabled = false;
    }
});

$("logoutButton").addEventListener("click", logout);

function panel(title, parent) {
    const box = element("section", "", "panel");
    box.append(element("h3", title));
    parent.append(box);
    return box;
}

function field(parent, name, label, type = "text", options = {}) {
    const wrapper = element("div");
    const caption = element("label", label);
    const input = element(type === "select" ? "select" : "input");

    input.name = name;
    input.required = options.required !== false;
    caption.append(input);

    if (type === "select") {
        for (const [value, text] of options.choices || []) {
            const option = element("option", text);
            option.value = value;
            input.append(option);
        }
    } else {
        input.type = type;
        if (options.min !== undefined) input.min = options.min;
        if (options.step !== undefined) input.step = options.step;
        if (options.value !== undefined) input.value = options.value;
        if (options.maxLength) input.maxLength = options.maxLength;
    }

    wrapper.append(caption);
    parent.append(wrapper);
    return input;
}

function formPanel(parent, title, endpoint, build, transform) {
    const box = panel(title, parent);
    const form = element("form");
    const fields = element("div", "", "fields");

    form.append(fields);
    build(fields, form);

    const submit = element("button", "Save Transaction");
    submit.type = "submit";

    form.append(submit);
    box.append(form);

    let requestId = null;

    form.addEventListener("submit", async event => {
        event.preventDefault();
        submit.disabled = true;

        try {
            const data = new FormData(form);

            if (!requestId) requestId = crypto.randomUUID();

            const body = transform
                ? transform(data, requestId)
                : Object.fromEntries(data.entries());

            const path = typeof endpoint === "function"
                ? endpoint(data)
                : endpoint;

            await api(path, {
                method: "POST",
                body
            });

            requestId = null;
            await navigate(currentPage);
            notify("Operation completed successfully.");

        } catch (error) {
            notify(error.message, true);
        } finally {
            submit.disabled = false;
        }
    });
}

function table(parent, rows, columns) {
    if (!rows.length) {
        parent.append(element("p", "No records found.", "muted"));
        return;
    }

    const wrapper = element("div", "", "table-wrap");
    const grid = element("table");
    const head = element("thead");
    const header = element("tr");

    columns.forEach(column => {
        header.append(element("th", column.replaceAll("_", " ")));
    });

    head.append(header);
    grid.append(head);

    const body = element("tbody");

    rows.forEach(record => {
        const row = element("tr");

        columns.forEach(column => {
            row.append(element("td", String(record[column] ?? "-")));
        });

        body.append(row);
    });

    grid.append(body);
    wrapper.append(grid);
    parent.append(wrapper);
}

async function records(parent, title, path, columns) {
    const box = panel(title, parent);
    const area = element("div");
    const controls = element("div", "", "toolbar");

    let offset = 0;
    const limit = 50;

    const previous = element("button", "Previous", "secondary");
    const next = element("button", "Next", "secondary");
    const status = element("span");

    controls.append(previous, status, next);
    box.append(area, controls);

    async function load() {
        previous.disabled = true;
        next.disabled = true;

        try {
            const rows = await api(`${path}?limit=${limit}&offset=${offset}`);

            area.replaceChildren();
            table(area, rows, columns);

            status.textContent = rows.length
                ? `${offset + 1}-${offset + rows.length}`
                : "No records";

            previous.disabled = offset === 0;
            next.disabled = rows.length < limit;

        } catch (error) {
            notify(error.message, true);
        }
    }

    previous.onclick = () => { offset = Math.max(0, offset - limit); load(); };
    next.onclick = () => { offset += limit; load(); };

    await load();
}

async function dashboard(parent) {
    const data = await api("/dashboard");

    parent.append(element("h2", data.shop_name));

    const cards = element("div", "", "stats");

    const stats = [
        ["Outstanding Debt", money(data.total_outstanding)],
        ["Total Credit Sales", money(data.total_credit)],
        ["Cash Loans", money(data.total_loans)],
        ["Credit Balance", money(data.credit_balance)],
        ["Loan Balance", money(data.loan_balance)],
        ["Total Repayments", money(data.total_repayments)],
        ["Customers", data.total_customers],
        ["Indebted Customers", data.indebted_customers],
        ["Products", data.total_products],
        ["Low Stock Products", data.low_stock_products],
        ["Overdue Transactions", data.overdue_transactions],
        ["Overdue Amount", money(data.overdue_amount)]
    ];

    stats.forEach(([label, value]) => {
        const card = element("div", "", "stat");
        card.append(element("small", label));
        card.append(element("strong", String(value ?? 0)));
        cards.append(card);
    });

    parent.append(cards);
}

async function customers(parent) {
    formPanel(parent, "Register Customer", "/customers", fields => {
        field(fields, "full_name", "Full name", "text", {maxLength:150});
        field(fields, "phone", "Phone number", "text", {maxLength:20});
        field(fields, "address", "Address", "text", {required:false,maxLength:255});
    });

    await records(parent, "Customer Records", "/customers",
        ["customer_id", "full_name", "phone", "address"]);
}

async function products(parent) {
    if (role === "SHOPKEEPER") {
        formPanel(parent, "Register Product", "/products", fields => {
            field(fields, "product_name", "Product name", "text", {maxLength:150});
            field(fields, "unit_price", "Unit price (TZS)", "number", {min:0.01,step:0.01});
            field(fields, "stock_quantity", "Initial stock", "number", {min:0,step:1});
        });

        formPanel(parent, "Restock Product",
            data => `/products/${encodeURIComponent(data.get("product_id"))}/restock`,
            fields => {
                field(fields, "product_id", "Product ID", "number", {min:1});
                field(fields, "quantity", "Additional quantity", "number", {min:1,step:1});
            },
            data => ({quantity: data.get("quantity")})
        );
    }

    await records(parent, "Product Inventory", "/products",
        ["product_id", "product_name", "unit_price", "stock_quantity", "is_active"]);
}

async function credit(parent) {
    const customers = await api("/customers?limit=200");
    const products = await api("/products?limit=200");

    const customerChoices = customers.map(c => [c.customer_id, c.full_name]);

    const productChoices = products.filter(p => p.is_active && p.stock_quantity > 0)
        .map(p => [p.product_id, `${p.product_name} - ${money(p.unit_price)}`]);

    formPanel(parent, "Create Credit Sale", "/credit-sales", (fields, form) => {
        field(fields, "customer_id", "Customer", "select", {choices:customerChoices});
        field(fields, "due_date", "Repayment due date", "date");

        const items = element("div");
        form.append(element("h3", "Sale Items"), items);

        function addItem() {
            const row = element("div", "", "item-row");

            field(row, "product_id", "Product", "select", {choices:productChoices});
            field(row, "quantity", "Quantity", "number", {min:1,step:1,value:1});

            const remove = element("button", "Remove", "danger");
            remove.type = "button";

            remove.onclick = () => {
                if (items.children.length > 1) row.remove();
            };

            row.append(remove);
            items.append(row);
        }

        addItem();

        const add = element("button", "Add Another Item", "secondary");
        add.type = "button";
        add.onclick = addItem;
        form.append(add);

    }, data => ({
        customer_id: data.get("customer_id"),
        due_date: data.get("due_date"),
        items: data.getAll("product_id").map((id, i) => ({
            product_id: id,
            quantity: data.getAll("quantity")[i]
        }))
    }));

    await records(parent, "Credit Sales", "/credit-sales",
        ["sale_id", "customer_id", "total_credit", "total_paid",
         "outstanding_balance", "due_date", "payment_status"]);
}

async function loans(parent) {
    if (role === "SHOPKEEPER") {
        const customers = await api("/customers?limit=200");

        formPanel(parent, "Issue Cash Loan", "/loans", fields => {
            field(fields, "customer_id", "Customer", "select", {
                choices: customers.map(c => [c.customer_id, c.full_name])
            });

            field(fields, "amount", "Loan amount (TZS)", "number", {min:0.01,step:0.01});
            field(fields, "due_date", "Repayment due date", "date");
        });
    }

    await records(parent, "Cash Loan Records", "/loans",
        ["loan_id", "customer_id", "principal_amount", "total_paid",
         "outstanding_balance", "due_date", "payment_status"]);
}

async function payments(parent) {
    for (const type of ["credit", "loan"]) {
        const key = type === "credit" ? "sale_id" : "loan_id";

        formPanel(parent, `Record ${type} repayment`, `/payments/${type}`, fields => {
            field(fields, key, type === "credit" ? "Credit Sale ID" : "Loan ID",
                "number", {min:1});

            field(fields, "amount", "Payment amount (TZS)",
                "number", {min:0.01,step:0.01});

            field(fields, "payment_method", "Payment method", "select", {
                choices: [["CASH","Cash"], ["MOBILE_MONEY","Mobile Money"]]
            });

            field(fields, "payment_reference", "Mobile money reference",
                "text", {required:false,maxLength:100});

        }, (data, requestId) => ({
            [key]: data.get(key),
            amount: data.get("amount"),
            payment_method: data.get("payment_method"),
            payment_reference: data.get("payment_reference") || null,
            request_id: requestId
        }));
    }

    await records(parent, "Payment History", "/payments",
        ["payment_id", "transaction_id", "debt_type", "amount",
         "payment_method", "payment_reference", "paid_at"]);
}

const pages = {
    audit: ["Audit Logs", parent =>
        records(parent, "System Activity", "/audit-logs",
            ["log_id", "user_id", "action",
             "entity_name", "entity_id", "created_at"])],
    dashboard: ["Dashboard", dashboard],
    customers: ["Customers", customers],
    products: ["Products & Inventory", products],
    credit: ["Credit Sales", credit],
    loans: ["Cash Loans", loans],
    payments: ["Repayments", payments],

    debts: ["Customer Debts", parent =>
        records(parent, "Customer Debt Report", "/reports/customer-debts",
            ["customer_id", "full_name", "phone", "credit_balance",
             "loan_balance", "total_outstanding"])],

    overdue: ["Overdue Debts", parent =>
        records(parent, "Overdue Debt Report", "/reports/overdue",
            ["full_name", "debt_type", "transaction_id", "due_date",
             "outstanding_balance", "days_overdue"])],

    stock: ["Low Stock", parent =>
        records(parent, "Products Requiring Restocking", "/reports/low-stock",
            ["product_id", "product_name", "stock_quantity", "unit_price"])]
};

async function navigate(page) {
    if (!token || !pages[page]) return;

    currentPage = page;
    const version = ++renderVersion;

    $("pageTitle").textContent = pages[page][0];
    $("notification").textContent = "";
    $("notification").className = "";

    $("navigation").querySelectorAll("button").forEach(button => {
        button.classList.toggle("active", button.dataset.page === page);
    });

    const container = element("div");
    $("content").replaceChildren(element("p", "Loading..."));

    try {
        await pages[page][1](container);

        if (version === renderVersion && token) {
            $("content").replaceChildren(container);
        }
    } catch (error) {
        if (version === renderVersion && token) {
            $("content").replaceChildren();
            notify(error.message, true);
        }
    }
}

$("navigation").addEventListener("click", event => {
    const button = event.target.closest("button[data-page]");
    if (button) navigate(button.dataset.page);
});

